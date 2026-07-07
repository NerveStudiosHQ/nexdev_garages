import React from "react"
import { motion, AnimatePresence } from "motion/react"
import { Icon } from "./icons"

/* Shared primitives that reproduce the original design language:
   dark monochrome, 1px white-alpha borders, white primary buttons. */

export function PrimaryButton({ children, onClick, className = "", small }) {
  return (
    <div
      onClick={onClick}
      className={`${small ? "h-[38px] px-5" : "h-10 px-5"} flex items-center bg-white text-black rounded-[9px] text-[13px] font-semibold cursor-pointer whitespace-nowrap hover:bg-white/[0.82] transition-colors ${className}`}
    >
      {children}
    </div>
  )
}

export function OutlineButton({ children, onClick, muted, className = "" }) {
  return (
    <div
      onClick={onClick}
      className={`h-[38px] px-[18px] flex items-center border rounded-[9px] text-[13px] font-medium cursor-pointer whitespace-nowrap transition-colors ${
        muted
          ? "border-white/[0.14] text-white/60 hover:bg-white/[0.08] hover:text-white"
          : "border-white/[0.18] text-white/85 hover:bg-white/[0.08] hover:border-white/[0.35]"
      } ${className}`}
    >
      {children}
    </div>
  )
}

export function CloseButton({ onClick, small }) {
  return (
    <div
      onClick={onClick}
      className={`${small ? "w-7 h-7 rounded-[7px] text-[12px]" : "w-8 h-8 rounded-lg text-[13px]"} flex items-center justify-center text-white/55 cursor-pointer hover:bg-white/10 hover:text-white transition-colors`}
    >
      <Icon name="close" className="w-3.5 h-3.5" />
    </div>
  )
}

export function Field({ label, children }) {
  return (
    <div className="flex flex-col gap-[7px]">
      <span className="text-[12.5px] font-medium text-white/65">{label}</span>
      {children}
    </div>
  )
}

export function TextInput({ value, onChange, placeholder, mono, onKeyDown, disabled }) {
  return (
    <input
      value={value}
      onChange={(e) => onChange(e.target.value)}
      onKeyDown={onKeyDown}
      placeholder={placeholder}
      disabled={disabled}
      className={`h-[42px] px-[14px] bg-white/5 border border-white/10 rounded-[9px] text-white text-[13px] font-medium focus:border-white/30 transition-colors ${
        mono ? "font-mono" : "font-sans"
      } ${disabled ? "opacity-50 cursor-not-allowed" : ""}`}
    />
  )
}

export function Select({ value, onChange, children }) {
  return (
    <div className="relative">
      <select
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className="w-full h-[42px] px-[14px] bg-white/5 border border-white/10 rounded-[9px] text-white font-sans text-[13px] font-medium appearance-none cursor-pointer focus:border-white/30 transition-colors [&>option]:bg-[#111] [&>option]:text-white"
      >
        {children}
      </select>
      <span className="absolute right-[14px] top-1/2 -translate-y-1/2 text-white/50 pointer-events-none">
        <Icon name="chevron-down" className="w-3 h-3" />
      </span>
    </div>
  )
}

export function Checkbox({ checked, onToggle, label }) {
  return (
    <div onClick={onToggle} className="flex items-center gap-[10px] cursor-pointer select-none">
      <div
        className={`w-[18px] h-[18px] rounded-[5px] border border-white/30 text-black flex items-center justify-center text-[11px] font-bold flex-shrink-0 ${
          checked ? "bg-white" : "bg-transparent"
        }`}
      >
        {checked ? <Icon name="check" className="w-3 h-3" /> : ""}
      </div>
      <span className="text-[13px] font-medium text-white/80">{label}</span>
    </div>
  )
}

function statVisuals(pct) {
  if (pct < 30) {
    return {
      fill: "bg-white/50",
      glow: "shadow-[inset_0_0_0_1px_rgba(255,255,255,0.12)]",
      card: "border-white/[0.14] bg-white/[0.05]",
      iconWrap: "bg-white/[0.08] border-white/[0.14] text-white/55",
      value: "text-white/75",
      warn: true,
    }
  }
  if (pct < 70) {
    return {
      fill: "bg-white/80",
      glow: "",
      card: "border-white/[0.09] bg-white/[0.035]",
      iconWrap: "bg-white/[0.06] border-white/[0.11] text-white/60",
      value: "text-white/85",
      warn: false,
    }
  }
  return {
    fill: "bg-white",
    glow: "shadow-[0_0_12px_rgba(255,255,255,0.15)]",
    card: "border-white/[0.08] bg-white/[0.03]",
    iconWrap: "bg-white/[0.07] border-white/[0.12] text-white/75",
    value: "text-white",
    warn: false,
  }
}

function VehicleStatCard({ icon, label, value, lowLabel = "Low" }) {
  const pct = Math.max(0, Math.min(100, Math.round(value ?? 0)))
  const tone = statVisuals(pct)

  return (
    <div className={`flex flex-col gap-3 p-3.5 rounded-[11px] border ${tone.card}`}>
      <div className="flex items-start justify-between gap-2">
        <div className="flex items-center gap-2.5 min-w-0">
          <div
            className={`w-9 h-9 rounded-[10px] border flex items-center justify-center flex-shrink-0 ${tone.iconWrap}`}
          >
            <Icon name={icon} className="w-[18px] h-[18px]" strokeWidth={1.75} />
          </div>
          <div className="flex flex-col min-w-0">
            <span className="text-[10.5px] font-semibold uppercase tracking-[0.08em] text-white/45 truncate">
              {label}
            </span>
            {tone.warn && (
              <span className="text-[10px] font-medium text-white/40 mt-0.5 flex items-center gap-1">
                <Icon name="wrench" className="w-3 h-3" strokeWidth={1.75} />
                {lowLabel}
              </span>
            )}
          </div>
        </div>
        <span className={`font-mono text-[17px] font-bold leading-none tabular-nums ${tone.value}`}>{pct}%</span>
      </div>

      <div className="h-2 bg-black/25 border border-white/[0.06] rounded-full overflow-hidden">
        <motion.div
          className={`h-full rounded-full ${tone.fill} ${tone.glow}`}
          initial={{ width: 0 }}
          animate={{ width: `${pct}%` }}
          transition={{ duration: 0.45, ease: "easeOut" }}
        />
      </div>
    </div>
  )
}

/** Fuel / engine / body condition row for expanded vehicle details. */
export function VehicleStatsPanel({ fuel, engine, body, labels }) {
  const lowLabel = labels.low || "Low"
  return (
    <div className="grid grid-cols-3 gap-3">
      <VehicleStatCard icon="fuel" label={labels.fuel} value={fuel} lowLabel={lowLabel} />
      <VehicleStatCard icon="engine" label={labels.engine} value={engine} lowLabel={lowLabel} />
      <VehicleStatCard icon="body" label={labels.body} value={body} lowLabel={lowLabel} />
    </div>
  )
}

/** @deprecated Use VehicleStatsPanel — kept for compatibility */
export function StatBar({ label, value }) {
  const pct = Math.max(0, Math.min(100, Math.round(value)))
  return (
    <div className="flex flex-col gap-1.5">
      <div className="flex justify-between text-[11.5px] font-medium text-white/50">
        <span>{label}</span>
        <span className="font-mono text-white/80">{pct}%</span>
      </div>
      <div className="h-[3px] bg-white/[0.12] rounded-sm overflow-hidden">
        <motion.div
          className="h-full bg-white rounded-sm"
          initial={{ width: 0 }}
          animate={{ width: `${pct}%` }}
          transition={{ duration: 0.4, ease: "easeOut" }}
        />
      </div>
    </div>
  )
}

/** Modal shell: plain dark overlay (no backdrop-filter — FiveM CEF constraint). */
export function Modal({ open, onClose, title, width = 400, children, footer }) {
  return (
    <AnimatePresence>
      {open && (
        <motion.div
          className="absolute inset-0 bg-black/[0.72] flex items-center justify-center z-20"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.14 }}
          onMouseDown={(e) => {
            if (e.target === e.currentTarget && onClose) onClose()
          }}
        >
          <motion.div
            className="bg-modal border border-white/[0.12] rounded-[14px] flex flex-col shadow-[0_30px_90px_rgba(0,0,0,0.85)]"
            style={{ width }}
            initial={{ opacity: 0, scale: 0.97 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.97 }}
            transition={{ duration: 0.16, ease: "easeOut" }}
          >
            <div className="flex items-center justify-between px-5 py-4 border-b border-white/[0.08]">
              <span className="text-[15px] font-semibold">{title}</span>
              <CloseButton small onClick={onClose} />
            </div>
            <div className="px-5 py-[18px] flex flex-col gap-4">{children}</div>
            {footer && (
              <div className="flex items-center justify-between px-5 py-4 border-t border-white/[0.08]">{footer}</div>
            )}
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  )
}

/** Screen-level toast (notices from flash / NUI events). */
export function Toast({ notice, position = "top-center" }) {
  const positionClass =
    position === "top-right"
      ? "fixed top-6 right-6"
      : "fixed top-6 left-1/2 -translate-x-1/2"

  const motionX = position === "top-right" ? 0 : "-50%"

  return (
    <AnimatePresence>
      {notice && (
        <motion.div
          key={notice.key}
          className={`${positionClass} bg-white text-black text-[12.5px] font-semibold px-[18px] py-[10px] rounded-[9px] shadow-[0_8px_30px_rgba(0,0,0,0.6)] z-[200] pointer-events-none max-w-[min(90vw,420px)] text-center leading-snug`}
          initial={{ opacity: 0, y: -10, x: motionX }}
          animate={{ opacity: 1, y: 0, x: motionX }}
          exit={{ opacity: 0, y: -6, x: motionX }}
          transition={{ duration: 0.2 }}
        >
          {notice.text}
        </motion.div>
      )}
    </AnimatePresence>
  )
}

/** Centered empty list placeholder with icon badge and optional hint text. */
export function EmptyState({ icon = "garage", title, description }) {
  return (
    <div className="flex-1 flex flex-col items-center justify-center px-10 py-16 min-h-[320px]">
      <div className="flex flex-col items-center text-center max-w-[300px]">
        <div className="relative mb-5">
          <div className="absolute inset-0 rounded-[18px] bg-white/[0.04] scale-[1.35] blur-lg" aria-hidden />
          <div className="relative w-[64px] h-[64px] rounded-[16px] bg-gradient-to-b from-white/[0.09] to-white/[0.02] border border-white/[0.12] flex items-center justify-center text-white/50 shadow-[inset_0_1px_0_rgba(255,255,255,0.08)]">
            <Icon name={icon} className="w-8 h-8" />
          </div>
        </div>
        <p className="text-[14px] font-semibold text-white/70 leading-snug">{title}</p>
        {description && <p className="text-[12.5px] text-white/38 mt-2 leading-relaxed">{description}</p>}
      </div>
    </div>
  )
}

/** 640×860 panel frame with header + footer, matching the mockup exactly. */
export function Panel({ icon, title, onClose, footerLeft, children }) {
  const headerIcon = icon ?? <Icon name="garage" className="w-[18px] h-[18px]" />
  return (
    <motion.div
      className="w-[640px] min-w-[640px] bg-panel border border-white/10 rounded-[14px] flex flex-col overflow-hidden relative shadow-[0_40px_120px_rgba(0,0,0,0.9),inset_0_1px_0_rgba(255,255,255,0.05)]"
      style={{ height: "min(860px, 92vh)" }}
      initial={{ opacity: 0, scale: 0.98, y: 8 }}
      animate={{ opacity: 1, scale: 1, y: 0 }}
      exit={{ opacity: 0, scale: 0.98, y: 8 }}
      transition={{ duration: 0.18, ease: "easeOut" }}
    >
      <div className="flex items-center justify-between px-5 py-[18px] border-b border-white/[0.08] flex-shrink-0">
        <div className="flex items-center gap-3">
          <div className="w-[34px] h-[34px] bg-white/[0.06] border border-white/[0.12] rounded-[9px] flex items-center justify-center text-white/85">
            {typeof headerIcon === "string" ? <span className="text-[14px] font-semibold">{headerIcon}</span> : headerIcon}
          </div>
          <div className="text-[17px] font-semibold">{title}</div>
        </div>
        <CloseButton onClick={onClose} />
      </div>

      {children}

      <div className="flex items-center justify-between px-5 py-[13px] border-t border-white/[0.08] flex-shrink-0">
        <span className="text-[12.5px] font-medium text-white/60">{footerLeft}</span>
        <div className="flex items-center gap-[7px] text-[11.5px] text-white/40">
          <span className="font-mono text-[10px] border border-white/[0.18] rounded px-1.5 py-0.5 text-white/65">ESC</span>
          <span>Close</span>
        </div>
      </div>

    </motion.div>
  )
}
