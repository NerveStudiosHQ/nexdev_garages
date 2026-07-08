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
    <span className="w-7 h-7 rounded-[8px] bg-white/[0.08] border border-white/[0.14] flex items-center justify-center text-white flex-shrink-0">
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
      <span className="text-[12px] font-medium text-white/70 whitespace-nowrap">{label}</span>
    </div>
  )
}

function StatRow({ label, value }) {
  const pct = Math.max(0, Math.min(100, Math.round(value ?? 0)))
  return (
    <div className="flex items-center gap-3">
      <span className="w-[52px] text-[12px] font-medium text-white/50 flex-shrink-0">{label}</span>
      <div className="flex-1 h-[4px] bg-black/25 rounded-full overflow-hidden">
        <motion.div
          className="h-full bg-accent/50 rounded-full"
          initial={{ width: 0 }}
          animate={{ width: `${pct}%` }}
          transition={{ duration: 0.45, ease: "easeOut" }}
        />
      </div>
      <span className="w-[38px] font-mono text-[12px] text-white/70 text-right tabular-nums flex-shrink-0">
        {pct}%
      </span>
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

/** Keyboard-driven actions drawer (Lua owns the input; `selected` comes from
    the nex:cinematicActions messages). */
function ActionsDrawer({ actions, fmt }) {
  if (!actions?.items?.length) return null

  return (
    <motion.div
      className="absolute right-10 bottom-10 w-[240px] bg-panel/95 border border-white/10 rounded-[14px] overflow-hidden shadow-[0_20px_60px_rgba(0,0,0,0.6),inset_0_1px_0_rgba(255,255,255,0.05)]"
      initial={{ opacity: 0, x: 12 }}
      animate={{ opacity: 1, x: 0 }}
      exit={{ opacity: 0, x: 12 }}
      transition={{ duration: 0.18, ease: "easeOut" }}
    >
      <div className="flex flex-col p-[6px] gap-[2px]">
        {actions.items.map((item, i) => {
          const selected = i + 1 === actions.selected
          return (
            <div
              key={item.id}
              className={`flex items-center gap-2.5 h-9 px-3 rounded-[9px] transition-colors ${
                selected ? "bg-accent text-accent-text" : "text-white/70"
              }`}
            >
              <Icon name={ACTION_ICONS[item.id] || "settings"} className="w-4 h-4 flex-shrink-0" />
              <span className="text-[12.5px] font-medium whitespace-nowrap overflow-hidden text-ellipsis">
                {item.label}
              </span>
              {item.cost > 0 && (
                <span
                  className={`ml-auto font-mono text-[11.5px] flex-shrink-0 ${
                    selected ? "text-accent-text/70" : "text-white/40"
                  }`}
                >
                  {fmt.money(item.cost)}
                </span>
              )}
            </div>
          )
        })}
      </div>
    </motion.div>
  )
}

export default function CinematicOverlay({ data, actions }) {
  const { vehicle, index, total, garageLabel, returnCost, effects, locale, format } = data || {}
  const t = makeT(locale)
  const fmt = makeFormatters(format)

  if (!vehicle) return null

  const out = vehicle.state === "out"
  const vignette = Math.max(0, Math.min(1, effects?.vignette ?? 0))

  return (
    <div className="absolute inset-0 pointer-events-none">
      {/* Full-screen black vignette with soft blurred-looking edges */}
      {vignette > 0 && (
        <motion.div
          className="absolute inset-0"
          style={{
            background:
              "radial-gradient(ellipse 74% 64% at 50% 46%, rgba(0,0,0,0) 0%, rgba(0,0,0,0) 40%, rgba(0,0,0,0.35) 62%, rgba(0,0,0,0.7) 80%, rgba(0,0,0,0.96) 100%)",
          }}
          initial={{ opacity: 0 }}
          animate={{ opacity: vignette }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.65, ease: "easeOut" }}
        />
      )}
      {/* Top-center: position in the list */}
      <motion.div
        className="absolute top-8 left-1/2 -translate-x-1/2 flex items-center gap-2 font-mono text-[12px] text-white/60"
        initial={{ opacity: 0, y: -8 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: -8 }}
        transition={{ duration: 0.2, ease: "easeOut" }}
      >
        <span className="text-white/35">‹</span>
        <span className="tabular-nums">
          {index} / {total}
        </span>
        <span className="text-white/35">›</span>
      </motion.div>

      {/* Bottom-left: vehicle info card */}
      <motion.div
        key={vehicle.plate}
        className="absolute bottom-10 left-10 w-[340px] bg-panel/95 border border-white/10 rounded-[14px] overflow-hidden shadow-[0_20px_60px_rgba(0,0,0,0.6),inset_0_1px_0_rgba(255,255,255,0.05)]"
        initial={{ opacity: 0, x: -12 }}
        animate={{ opacity: 1, x: 0 }}
        exit={{ opacity: 0, x: -12 }}
        transition={{ duration: 0.2, ease: "easeOut" }}
      >
        <div className="flex flex-col gap-[7px] px-5 pt-4 pb-3.5 border-b border-white/[0.08]">
          {garageLabel && (
            <span className="text-[11.5px] font-medium text-white/45 whitespace-nowrap overflow-hidden text-ellipsis">
              {garageLabel}
            </span>
          )}
          <div className="flex items-center justify-between gap-3">
            <span className="text-[17px] font-semibold whitespace-nowrap overflow-hidden text-ellipsis">
              {vehicle.name}
            </span>
            <span className="inline-flex items-center h-[21px] px-[7px] font-mono text-[11px] font-semibold text-accent-text bg-accent rounded-[6px] whitespace-nowrap flex-shrink-0">
              {vehicle.plate}
            </span>
          </div>
          {out && (
            <span className="text-[12px] font-medium text-white/50">
              {t("filterOut")}
              {returnCost > 0 && ` · ${fmt.money(returnCost)}`}
            </span>
          )}
          {(vehicle.financed || vehicle.sharedAccess || vehicle.needsService) && (
            <div className="flex items-center gap-2 flex-wrap">
              {vehicle.financed && (
                <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-medium text-white/45 border border-white/[0.14] rounded-[6px] whitespace-nowrap">
                  {t("vehicleFinanced")}
                </span>
              )}
              {vehicle.sharedAccess && (
                <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-medium text-white/45 border border-white/[0.14] rounded-[6px] whitespace-nowrap">
                  {t("sharedVehicle")}
                </span>
              )}
              {vehicle.needsService && (
                <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-medium text-white/45 border border-white/[0.14] rounded-[6px] whitespace-nowrap">
                  {t("vehicleNeedsService")}
                </span>
              )}
            </div>
          )}
        </div>

        <div className="flex flex-col gap-2.5 px-5 py-3.5">
          <StatRow label={t("fuel")} value={vehicle.fuel} />
          <StatRow label={t("engine")} value={vehicle.engine} />
          <StatRow label={t("body")} value={vehicle.body} />
        </div>

        {(vehicle.mileage > 0 || vehicle.speedClass || vehicle.speedClassLabel) && (
          <div className="flex items-center justify-between gap-3 px-5 py-[11px] border-t border-white/[0.08]">
            {vehicle.mileage > 0 ? (
              <span className="text-[12.5px] text-white/50">
                {t("mileage")}{" "}
                <span className="font-mono font-medium text-white/65">{Math.round(vehicle.mileage)} km</span>
              </span>
            ) : (
              <span />
            )}
            {(vehicle.speedClassLabel || vehicle.speedClass) && (
              <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-bold text-white/90 border border-white/[0.22] rounded-[6px] whitespace-nowrap bg-white/[0.06]">
                {vehicle.speedClassLabel || vehicle.speedClass}
              </span>
            )}
          </div>
        )}
      </motion.div>

      {/* Bottom-right: actions drawer (UP to open, Lua drives the selection) */}
      <AnimatePresence>{actions && <ActionsDrawer key="actions" actions={actions} fmt={fmt} />}</AnimatePresence>

      {/* Bottom-center: controls bar */}
      <motion.div
        className="absolute bottom-5 left-1/2 -translate-x-1/2"
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: 10 }}
        transition={{ duration: 0.2, ease: "easeOut" }}
      >
        <div className="flex items-center gap-5 h-12 px-5 bg-panel/95 border border-white/10 rounded-[14px] shadow-[0_20px_60px_rgba(0,0,0,0.6),inset_0_1px_0_rgba(255,255,255,0.05)]">
          <ControlHint icons={["arrow-left", "arrow-right"]} label={t("cinematicBrowse")} />
          <span className="w-px h-5 bg-white/[0.08]" />
          <ControlHint icons={["enter"]} label={t("cinematicDrive")} />
          <span className="w-px h-5 bg-white/[0.08]" />
          <ControlHint icons={["arrow-up"]} label={t("cinematicActions")} />
          <span className="w-px h-5 bg-white/[0.08]" />
          <ControlHint icons={["backspace"]} label={t("cinematicExit")} />
        </div>
      </motion.div>
    </div>
  )
}
