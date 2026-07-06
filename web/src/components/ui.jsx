import React from "react"
import { motion, AnimatePresence } from "motion/react"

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
      ✕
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

export function TextInput({ value, onChange, placeholder, mono, onKeyDown }) {
  return (
    <input
      value={value}
      onChange={(e) => onChange(e.target.value)}
      onKeyDown={onKeyDown}
      placeholder={placeholder}
      className={`h-[42px] px-[14px] bg-white/5 border border-white/10 rounded-[9px] text-white text-[13px] font-medium focus:border-white/30 transition-colors ${
        mono ? "font-mono" : "font-sans"
      }`}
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
      <span className="absolute right-[14px] top-1/2 -translate-y-1/2 text-[10px] text-white/50 pointer-events-none">▼</span>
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
        {checked ? "✓" : ""}
      </div>
      <span className="text-[13px] font-medium text-white/80">{label}</span>
    </div>
  )
}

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

/** Bottom-center white toast (the mockup's "notice"). */
export function Toast({ notice }) {
  return (
    <AnimatePresence>
      {notice && (
        <motion.div
          key={notice.key}
          className="absolute bottom-[62px] left-1/2 bg-white text-black text-[12.5px] font-semibold px-[18px] py-[10px] rounded-[9px] shadow-[0_8px_30px_rgba(0,0,0,0.6)] whitespace-nowrap z-10"
          initial={{ opacity: 0, y: 10, x: "-50%" }}
          animate={{ opacity: 1, y: 0, x: "-50%" }}
          exit={{ opacity: 0, y: 6, x: "-50%" }}
          transition={{ duration: 0.2 }}
        >
          {notice.text}
        </motion.div>
      )}
    </AnimatePresence>
  )
}

/** 640×860 panel frame with header + footer, matching the mockup exactly. */
export function Panel({ icon = "▣", title, onClose, footerLeft, children, toast }) {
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
          <div className="w-[34px] h-[34px] bg-white/[0.06] border border-white/[0.12] rounded-[9px] flex items-center justify-center text-[14px] text-white/85">
            {icon}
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

      <Toast notice={toast} />
    </motion.div>
  )
}
