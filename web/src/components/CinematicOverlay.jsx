import React from "react"
import { motion, AnimatePresence } from "motion/react"
import { makeFormatters, makeT } from "../lib/format"
import { Icon } from "./icons"

/* Slim HUD for the in-world cinematic garage browser. Input stays in-game
   (Lua owns the controls) — the whole overlay is pointer-events-none and
   there is no dark backdrop over the scene. */

/** Full-screen transition wipe: ONE slightly-skewed black panel sweeps across
    the whole screen in a single direction — in from the left, screen fully
    covered at ~450ms (the Lua side cuts behind it at WIPE_COVER_MS), holds,
    then continues out the right side. Both vertical edges carry a glowing
    accent line so the leading edge glows on the way in AND on the way out.
    Plays on cinematic entry and exit. */
const WIPE_EASE = [0.76, 0, 0.24, 1]

export function CinematicWipe() {
  const [phase, setPhase] = React.useState("cover")

  React.useEffect(() => {
    const timer = setTimeout(() => setPhase("exit"), 800)
    return () => clearTimeout(timer)
  }, [])

  return (
    <div className="absolute inset-0 z-[400] overflow-hidden pointer-events-none">
      <motion.div
        className="absolute -top-[15%] -bottom-[15%] -left-[25%] w-[150%] bg-[#070709]"
        initial={{ x: "-95%", skewX: -12 }}
        animate={{ x: phase === "cover" ? "0%" : "95%", skewX: -12 }}
        transition={{ duration: 0.45, ease: WIPE_EASE }}
      >
        <span className="absolute right-0 inset-y-0 w-[3px] bg-accent shadow-[0_0_18px_2px] shadow-accent/50" />
        <span className="absolute left-0 inset-y-0 w-[3px] bg-accent shadow-[0_0_18px_2px] shadow-accent/50" />
      </motion.div>
    </div>
  )
}

function IconKey({ name }) {
  return (
    <span className="w-7 h-7 rounded-[8px] bg-[#0c0c0f]/[0.82] border border-accent/[0.45] text-accent flex items-center justify-center flex-shrink-0 shadow-[0_4px_16px_rgba(0,0,0,0.45)]">
      <Icon name={name} className="w-3.5 h-3.5" />
    </span>
  )
}

function ControlHint({ icons, label }) {
  return (
    <div className="flex items-center gap-2">
      <div className="flex items-center gap-1">
        {icons.map((name) => (
          <IconKey key={name} name={name} />
        ))}
      </div>
      <span className="text-[12.5px] font-semibold text-white/90 whitespace-nowrap">{label}</span>
    </div>
  )
}

/** One big open-air stat: tiny tracked label, large number, thin fill bar.
    No panel behind it — text shadows carry the readability. */
function StatBlock({ label, value }) {
  const pct = Math.max(0, Math.min(100, Math.round(value ?? 0)))
  return (
    <div className="flex flex-col gap-2 w-[96px]">
      <span className="text-[13px] font-semibold text-white/65 cine-text-shadow whitespace-nowrap">{label}</span>
      <span className="font-mono text-[34px] font-semibold leading-none tabular-nums text-white cine-text-shadow">
        {pct}
        <span className="text-[15px] font-medium text-white/55 ml-0.5">%</span>
      </span>
      <div className="h-[3px] bg-white/[0.18] rounded-full overflow-hidden">
        <motion.div
          className="h-full bg-accent rounded-full"
          initial={{ width: 0 }}
          animate={{ width: `${pct}%` }}
          transition={{ duration: 0.5, ease: "easeOut" }}
        />
      </div>
    </div>
  )
}

const ACTION_ICONS = {
  pin: "star",
  repair: "wrench",
  track: "map-pin",
  transfer: "swap",
  share: "users",
  sell: "dollar",
  rename: "pencil",
  goInside: "arrow-enter",
}

/** Keyboard-driven actions bar — a row of buttons across the top of the
    screen while the drawer is open. LEFT/RIGHT move the selection in-game. */
function ActionsBar({ actions, fmt, t }) {
  if (!actions?.items?.length) return null

  return (
    <motion.div
      className="absolute top-0 inset-x-0 flex flex-col items-center gap-3 pt-8 px-10"
      initial={{ opacity: 0, y: -18 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -18 }}
      transition={{ duration: 0.26, ease: [0.22, 1, 0.36, 1] }}
    >
      <div className="flex items-stretch justify-center gap-2.5 flex-wrap max-w-full">
        {actions.items.map((item, i) => {
          const selected = i + 1 === actions.selected
          return (
            <motion.div
              key={item.id}
              animate={{ scale: selected ? 1.06 : 1 }}
              transition={{ duration: 0.16, ease: "easeOut" }}
              className={`flex items-center gap-2.5 h-11 px-5 rounded-[10px] border ${
                selected
                  ? "bg-accent border-accent text-accent-text shadow-[0_0_0_1px_rgba(0,0,0,0.5),0_10px_36px_-8px_rgba(0,0,0,0.7)]"
                  : "bg-ox-surface/[0.92] border-ox-border-light text-ox-subtle shadow-[0_0_0_1px_rgba(0,0,0,0.5),0_6px_24px_-6px_rgba(0,0,0,0.6)]"
              }`}
            >
              <Icon
                name={ACTION_ICONS[item.id] || "settings"}
                className={`w-4 h-4 flex-shrink-0 ${selected ? "" : "text-accent"}`}
              />
              <span className="text-[13.5px] font-semibold whitespace-nowrap">{item.label}</span>
              {item.cost > 0 && (
                <span
                  className={`font-mono text-[12px] font-bold tabular-nums flex-shrink-0 ${
                    selected ? "text-accent-text/75" : "text-ox-muted"
                  }`}
                >
                  {fmt.money(item.cost)}
                </span>
              )}
            </motion.div>
          )
        })}
      </div>
      <span className="text-[11.5px] font-medium text-white/60 cine-text-shadow">← → · Enter · Esc</span>
    </motion.div>
  )
}

export default function CinematicOverlay({ data, actions }) {
  const { vehicle, index, total, garageLabel, returnCost, effects, features, locale, format } = data || {}
  const t = makeT(locale)
  const fmt = makeFormatters(format)

  if (!vehicle) return null

  const out = vehicle.state === "out"
  const vignette = Math.max(0, Math.min(1, effects?.vignette ?? 0))

  // Status flags rendered as open text next to the plate — no chips, no boxes
  const flags = [
    out && {
      text: returnCost > 0 ? `${t("filterOut")} · ${fmt.money(returnCost)}` : t("filterOut"),
      accent: true,
    },
    vehicle.financed && { text: t("vehicleFinanced") },
    vehicle.sharedAccess && { text: t("sharedVehicle") },
    vehicle.needsService && { text: t("vehicleNeedsService") },
  ].filter(Boolean)

  const pad2 = (n) => String(Math.max(0, n || 0)).padStart(2, "0")

  return (
    <div className="absolute inset-0 pointer-events-none">
      {/* Edge vignette — a deep soft gradient drawn in CEF (the game can't be
          blurred from here); the showroom darkness handles the scene itself. */}
      {vignette > 0 && (
        <motion.div
          className="absolute inset-0"
          style={{
            background:
              "radial-gradient(ellipse 74% 64% at 50% 46%, rgba(0,0,0,0) 0%, rgba(0,0,0,0) 48%, rgba(0,0,0,0.18) 68%, rgba(0,0,0,0.38) 86%, rgba(0,0,0,0.52) 100%)",
          }}
          initial={{ opacity: 0 }}
          animate={{ opacity: vignette }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.65, ease: "easeOut" }}
        />
      )}
      {/* Top of the screen: the navigation zone. While browsing it shows the
          position counter with the control hints right underneath; opening the
          drawer swaps the whole zone for the actions button bar. */}
      <AnimatePresence mode="wait">
        {!actions ? (
          <motion.div
            key="browse-top"
            className="absolute top-8 inset-x-0 flex flex-col items-center gap-[18px]"
            initial={{ opacity: 0, y: -10 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -10 }}
            transition={{ duration: 0.22, ease: "easeOut" }}
          >
            <div className="flex items-center gap-4 cine-text-shadow">
              <span className="text-white/40 text-[17px]">‹</span>
              <span className="font-mono text-[16px] font-semibold tabular-nums text-white/90">
                {pad2(index)} <span className="text-white/40">/ {pad2(total)}</span>
              </span>
              <span className="text-white/40 text-[17px]">›</span>
            </div>

            <div className="flex items-center gap-5 cine-text-shadow">
              <ControlHint icons={["arrow-left", "arrow-right"]} label={t("cinematicBrowse")} />
              <span className="w-px h-5 bg-white/[0.18]" />
              <ControlHint icons={["enter"]} label={t("cinematicDrive")} />
              <span className="w-px h-5 bg-white/[0.18]" />
              <ControlHint icons={["arrow-up"]} label={t("cinematicActions")} />
              <span className="w-px h-5 bg-white/[0.18]" />
              <ControlHint icons={["backspace"]} label={t("cinematicExit")} />
            </div>
          </motion.div>
        ) : (
          <ActionsBar key="actions-top" actions={actions} fmt={fmt} t={t} />
        )}
      </AnimatePresence>

      {/* Bottom-left: big open typography straight on the scene — garage label,
          display-size vehicle name, plate + status flags. No card, no borders. */}
      {/* Widths here are design pixels, not vw — the page is zoomed to a
          1920x1080 design space, so viewport units would resolve against the
          real screen and blow this column out on a 4K display. */}
      <motion.div
        key={vehicle.plate}
        className="absolute bottom-12 left-12 max-w-[840px] flex flex-col gap-3"
        initial={{ opacity: 0, y: 22 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: 22 }}
        transition={{ duration: 0.34, ease: [0.22, 1, 0.36, 1] }}
      >
        {garageLabel && (
          <span className="text-[15px] font-semibold text-white/60 cine-text-shadow">{garageLabel}</span>
        )}
        <h1 className="text-[58px] font-extrabold leading-[1.02] tracking-[-0.015em] text-white cine-text-shadow [overflow-wrap:anywhere]">
          {vehicle.name}
        </h1>
        <div className="flex items-baseline gap-x-5 gap-y-1 flex-wrap">
          <span className="font-mono text-[21px] font-semibold text-accent cine-text-shadow whitespace-nowrap">
            {vehicle.plate}
          </span>
          {flags.map((flag) => (
            <span
              key={flag.text}
              className={`text-[14px] font-semibold cine-text-shadow whitespace-nowrap ${
                flag.accent ? "text-accent" : "text-white/60"
              }`}
            >
              {flag.text}
            </span>
          ))}
        </div>
      </motion.div>

      {/* Bottom-right: stats spread out as big numbers, mileage / class /
          performance mods as quiet lines underneath — same no-box treatment. */}
      <motion.div
        key={`stats-${vehicle.plate}`}
        className="absolute bottom-12 right-12 flex flex-col items-end gap-4"
        initial={{ opacity: 0, y: 22 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: 22 }}
        transition={{ duration: 0.34, ease: [0.22, 1, 0.36, 1], delay: 0.04 }}
      >
        <div className="flex items-end gap-8">
          <StatBlock label={t("fuel")} value={vehicle.fuel} />
          <StatBlock label={t("engine")} value={vehicle.engine} />
          <StatBlock label={t("body")} value={vehicle.body} />
        </div>

        {(vehicle.mileage > 0 || vehicle.speedClassLabel || vehicle.speedClass) && (
          <div className="flex items-baseline gap-2.5 text-[13px] font-medium text-white/60 cine-text-shadow">
            {vehicle.mileage > 0 && (
              <span>
                <span className="font-mono text-white/80">{Math.round(vehicle.mileage)}</span> km
              </span>
            )}
            {vehicle.mileage > 0 && (vehicle.speedClassLabel || vehicle.speedClass) && (
              <span className="text-white/30">·</span>
            )}
            {(vehicle.speedClassLabel || vehicle.speedClass) && (
              <span className="font-semibold text-white/80">
                {vehicle.speedClassLabel || vehicle.speedClass}
              </span>
            )}
          </div>
        )}

        {features?.vehicleMods && (vehicle.performanceMods || []).length > 0 && (
          <div className="flex flex-col items-end gap-1.5">
            {(vehicle.performanceMods || []).map((mod) => (
              <div key={mod.id} className="flex items-baseline gap-3 text-[12.5px] cine-text-shadow">
                <span className="text-white/45">{mod.label}</span>
                <span className="font-medium text-white/80">{mod.value}</span>
              </div>
            ))}
          </div>
        )}
      </motion.div>

    </div>
  )
}
