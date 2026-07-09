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
      <div className="flex-1 h-[4px] bg-white/10 rounded-full overflow-hidden">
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

/** Keyboard-driven actions drawer — rises from the bottom control bar when opened. */
function ActionsDrawer({ actions, fmt, t }) {
  if (!actions?.items?.length) return null

  return (
    <motion.div
      className="w-[min(380px,calc(100vw-2rem))] cine-actions rounded-[16px] overflow-hidden origin-bottom"
      initial={{ opacity: 0, y: 28, scale: 0.94 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      exit={{ opacity: 0, y: 18, scale: 0.97 }}
      transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
    >
      <div className="cine-actions-header flex items-center justify-between gap-3 px-4 py-3 cine-text-shadow">
        <span className="text-[13px] font-semibold text-white">{t("cinematicActions")}</span>
        <span className="text-[11px] font-medium text-white/70 whitespace-nowrap">↑ ↓ · Enter · Esc</span>
      </div>

      <div className="flex flex-col p-2 gap-1 max-h-[min(320px,42vh)] overflow-y-auto">
        {actions.items.map((item, i) => {
          const selected = i + 1 === actions.selected
          return (
            <motion.div
              key={item.id}
              layout
              className={`relative flex items-center gap-3 min-h-[42px] px-3.5 py-2 rounded-[10px] transition-colors ${
                selected
                  ? "bg-accent text-accent-text shadow-[0_0_0_1px_rgba(255,255,255,0.12)]"
                  : "text-white cine-text-shadow"
              }`}
            >
              {selected && (
                <motion.span
                  layoutId="cine-action-indicator"
                  className="absolute left-0 inset-y-2 w-[3px] rounded-full bg-accent-text/80"
                  aria-hidden
                  transition={{ duration: 0.18, ease: "easeOut" }}
                />
              )}
              <Icon name={ACTION_ICONS[item.id] || "settings"} className="w-4 h-4 flex-shrink-0" />
              <span className="text-[13.5px] font-medium leading-tight">{item.label}</span>
              {item.cost > 0 && (
                <span
                  className={`ml-auto font-mono text-[12px] flex-shrink-0 ${
                    selected ? "text-accent-text/75" : "text-white/45"
                  }`}
                >
                  {fmt.money(item.cost)}
                </span>
              )}
            </motion.div>
          )
        })}
      </div>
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

  return (
    <div className="absolute inset-0 pointer-events-none">
      {/* Edge vignette — hide while the actions list is open so it does not
          stack a dark layer behind the transparent menu on the right. */}
      {vignette > 0 && !actions && (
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
        className="absolute bottom-10 left-10 w-[340px] cine-hud rounded-[14px] overflow-hidden"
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

        {features?.vehicleMods && (vehicle.engineModLabel || vehicle.turboLabel) && (
          <div className="flex flex-col gap-2.5 px-5 py-3.5 border-t border-white/[0.08]">
            {features?.showEngineMod && vehicle.engineModLabel && (
              <div className="flex items-center justify-between gap-3 text-[12.5px]">
                <span className="text-white/45">{t("vehicleEngineUpgrade")}</span>
                <span className="font-medium text-white/75">{vehicle.engineModLabel}</span>
              </div>
            )}
            {features?.showTurbo && vehicle.turboLabel && (
              <div className="flex items-center justify-between gap-3 text-[12.5px]">
                <span className="text-white/45">{t("vehicleTurbo")}</span>
                <span className="font-medium text-white/75">{vehicle.turboLabel}</span>
              </div>
            )}
          </div>
        )}
      </motion.div>

      {/* Bottom-center dock: actions rise above the control bar */}
      <motion.div
        className="absolute bottom-5 left-1/2 -translate-x-1/2 z-20 flex flex-col items-center gap-3"
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: 10 }}
        transition={{ duration: 0.2, ease: "easeOut" }}
      >
        <AnimatePresence mode="popLayout">
          {actions && <ActionsDrawer key="actions" actions={actions} fmt={fmt} t={t} />}
        </AnimatePresence>

        <motion.div
          className={`flex items-center gap-5 h-12 px-5 cine-hud rounded-[14px] ${
            actions ? "ring-1 ring-accent/35" : ""
          }`}
          animate={actions ? { scale: 1.02 } : { scale: 1 }}
          transition={{ duration: 0.22, ease: "easeOut" }}
        >
          <ControlHint icons={["arrow-left", "arrow-right"]} label={t("cinematicBrowse")} />
          <span className="w-px h-5 bg-white/[0.08]" />
          <ControlHint icons={["enter"]} label={t("cinematicDrive")} />
          <span className="w-px h-5 bg-white/[0.08]" />
          <div className={actions ? "rounded-[10px] bg-accent/15 px-2 py-1 -my-1" : ""}>
            <ControlHint icons={["arrow-up"]} label={t("cinematicActions")} />
          </div>
          <span className="w-px h-5 bg-white/[0.08]" />
          <ControlHint icons={["backspace"]} label={t("cinematicExit")} />
        </motion.div>
      </motion.div>
    </div>
  )
}
