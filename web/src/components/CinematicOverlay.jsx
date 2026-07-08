import React from "react"
import { motion } from "motion/react"
import { makeFormatters, makeT } from "../lib/format"
import { Icon } from "./icons"

/* Slim HUD for the in-world cinematic garage browser. Input stays in-game
   (Lua owns the controls) — the whole overlay is pointer-events-none and
   there is no dark backdrop over the scene. */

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

export default function CinematicOverlay({ data }) {
  const { vehicle, index, total, garageLabel, returnCost, locale, format } = data || {}
  const t = makeT(locale)
  const fmt = makeFormatters(format)

  if (!vehicle) return null

  const out = vehicle.state === "out"

  return (
    <div className="absolute inset-0 pointer-events-none">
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
          <ControlHint icons={["car"]} label={t("cinematicDrive")} />
          <span className="w-px h-5 bg-white/[0.08]" />
          <ControlHint icons={["close"]} label={t("cinematicExit")} />
        </div>
      </motion.div>
    </div>
  )
}
