import React, { useEffect, useRef, useState } from "react"
import { createPortal } from "react-dom"
import { motion, AnimatePresence } from "motion/react"
import { Icon } from "./icons"

/* Shared primitives that reproduce the original design language:
   dark monochrome, 1px white-alpha borders, white primary buttons.

   Sizing scale (keep consistent everywhere):
   - standalone controls / inputs / header buttons: h-10 (40px), rounded-[10px]
   - in-row / in-list actions: h-9 (36px)
   - badges & chips: h-[21px], rounded-[6px] */

export function PrimaryButton({ children, onClick, className = "", small }) {
  return (
    <div
      onClick={onClick}
      className={`${small ? "h-9 px-4" : "h-10 px-5"} inline-flex items-center gap-2 bg-accent text-accent-text rounded-[10px] text-[13px] font-semibold cursor-pointer whitespace-nowrap hover:bg-accent/[0.82] transition-colors ${className}`}
    >
      {children}
    </div>
  )
}

export function OutlineButton({ children, onClick, muted, small, className = "" }) {
  return (
    <div
      onClick={onClick}
      className={`${small ? "h-9 px-[14px]" : "h-10 px-[18px]"} inline-flex items-center gap-2 border rounded-[10px] text-[13px] font-medium cursor-pointer whitespace-nowrap transition-colors ${
        muted
          ? "border-white/[0.14] text-white/60 hover:bg-white/[0.08] hover:text-white"
          : "border-white/[0.18] text-white/85 hover:bg-white/[0.08] hover:border-white/[0.35]"
      } ${className}`}
    >
      {children}
    </div>
  )
}

/** Joined row of related actions: one bordered container, hairline dividers between items.
    Set the height on the group (e.g. className="h-9"); buttons stretch to fill. */
export function ActionGroup({ children, className = "" }) {
  return (
    <div
      className={`inline-flex items-stretch rounded-[10px] border border-white/[0.14] bg-white/[0.02] overflow-hidden divide-x divide-white/[0.09] ${className}`}
    >
      {children}
    </div>
  )
}

export function GroupButton({ children, onClick, disabled, className = "" }) {
  return (
    <div
      onClick={disabled ? undefined : onClick}
      className={`px-[14px] inline-flex items-center gap-1.5 text-[12.5px] font-medium cursor-pointer whitespace-nowrap text-white/65 hover:bg-white/[0.08] hover:text-white transition-colors ${
        disabled ? "opacity-40 pointer-events-none" : ""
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
      className={`h-10 px-[14px] bg-white/5 border border-white/10 rounded-[10px] text-white text-[13px] font-medium focus:border-white/30 transition-colors ${
        mono ? "font-mono" : "font-sans"
      } ${disabled ? "opacity-50 cursor-not-allowed" : ""}`}
    />
  )
}

/** Custom themed dropdown. Keeps the native-select API — pass <option> children,
    onChange receives the option's value as a string. The menu renders through a
    portal so it never gets clipped by panel/modal overflow. */
export function Select({ value, onChange, children, className = "" }) {
  const options = []
  React.Children.forEach(children, (child) => {
    if (React.isValidElement(child) && child.type === "option") {
      options.push({ value: String(child.props.value ?? ""), label: child.props.children })
    }
  })

  const [open, setOpen] = useState(false)
  const [pos, setPos] = useState(null)
  const [highlight, setHighlight] = useState(-1)
  const triggerRef = useRef(null)
  const menuRef = useRef(null)
  const optionsRef = useRef(options)
  const highlightRef = useRef(highlight)
  optionsRef.current = options
  highlightRef.current = highlight

  const selectedIndex = options.findIndex((o) => o.value === String(value ?? ""))
  const shown = options[selectedIndex] ?? options[0]

  const pick = (opt) => {
    setOpen(false)
    if (opt) onChange(opt.value)
  }
  const pickRef = useRef(pick)
  pickRef.current = pick

  const openMenu = () => {
    const r = triggerRef.current?.getBoundingClientRect()
    if (!r || !options.length) return
    const estimated = Math.min(240, options.length * 34 + 10)
    const fitsBelow = r.bottom + 6 + estimated <= window.innerHeight - 8
    setPos({
      left: r.left,
      width: r.width,
      top: fitsBelow ? r.bottom + 6 : undefined,
      bottom: fitsBelow ? undefined : window.innerHeight - r.top + 6,
    })
    setHighlight(selectedIndex)
    setOpen(true)
  }

  // Window-capture listeners so an open menu swallows the events that would
  // otherwise close the whole panel (Escape) or the parent modal (mousedown).
  useEffect(() => {
    if (!open) return

    const onDown = (e) => {
      if (menuRef.current?.contains(e.target) || triggerRef.current?.contains(e.target)) return
      e.stopPropagation()
      setOpen(false)
    }
    const onKey = (e) => {
      if (e.key === "Escape") {
        e.stopPropagation()
        setOpen(false)
      } else if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault()
        e.stopPropagation()
        const len = optionsRef.current.length
        if (!len) return
        setHighlight((h) => (e.key === "ArrowDown" ? (h + 1) % len : (h - 1 + len) % len))
      } else if (e.key === "Enter") {
        e.stopPropagation()
        pickRef.current(optionsRef.current[highlightRef.current])
      }
    }
    const onScroll = (e) => {
      if (menuRef.current?.contains(e.target)) return
      setOpen(false)
    }
    const onResize = () => setOpen(false)
    // The menu is portaled to <body>, so it wouldn't inherit the app's
    // hide/close state — drop it when the game hides or closes the UI.
    const onMessage = (e) => {
      const action = e.data?.action
      if (action === "nex:hide" || action === "nex:close") setOpen(false)
    }

    window.addEventListener("mousedown", onDown, true)
    window.addEventListener("keydown", onKey, true)
    window.addEventListener("scroll", onScroll, true)
    window.addEventListener("resize", onResize)
    window.addEventListener("message", onMessage)
    return () => {
      window.removeEventListener("mousedown", onDown, true)
      window.removeEventListener("keydown", onKey, true)
      window.removeEventListener("scroll", onScroll, true)
      window.removeEventListener("resize", onResize)
      window.removeEventListener("message", onMessage)
    }
  }, [open])

  // Keep the highlighted option in view while navigating with the keyboard.
  useEffect(() => {
    if (!open) return
    menuRef.current?.querySelector(`[data-idx="${highlight}"]`)?.scrollIntoView({ block: "nearest" })
  }, [open, highlight])

  return (
    <div className={className}>
      <div
        ref={triggerRef}
        onClick={() => (open ? setOpen(false) : openMenu())}
        className={`w-full h-10 px-[14px] bg-white/5 border rounded-[10px] flex items-center justify-between gap-2 text-[13px] font-medium cursor-pointer select-none transition-colors ${
          open ? "border-white/30" : "border-white/10 hover:border-white/[0.22]"
        }`}
      >
        <span className={`truncate ${shown && shown.value !== "" ? "text-white" : "text-white/40"}`}>
          {shown?.label ?? "—"}
        </span>
        <motion.span
          className="text-white/50 inline-flex flex-shrink-0"
          animate={{ rotate: open ? 180 : 0 }}
          transition={{ duration: 0.15 }}
        >
          <Icon name="chevron-down" className="w-3 h-3" />
        </motion.span>
      </div>

      {createPortal(
        <AnimatePresence>
          {open && pos && (
            <motion.div
              ref={menuRef}
              data-nex-select-menu
              className="fixed z-[500] max-h-[240px] overflow-y-auto bg-[#131316] border border-white/[0.12] rounded-[10px] shadow-[0_18px_50px_rgba(0,0,0,0.75)] py-[5px]"
              style={{ left: pos.left, width: pos.width, top: pos.top, bottom: pos.bottom }}
              initial={{ opacity: 0, y: pos.top != null ? -4 : 4, scale: 0.99 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: pos.top != null ? -4 : 4, scale: 0.99 }}
              transition={{ duration: 0.12, ease: "easeOut" }}
            >
              {options.map((o, i) => {
                const isSelected = i === selectedIndex
                return (
                  <div
                    key={`${o.value}-${i}`}
                    data-idx={i}
                    onClick={() => pick(o)}
                    onMouseEnter={() => setHighlight(i)}
                    className={`mx-[5px] px-[9px] h-[34px] flex items-center justify-between gap-2 rounded-[7px] text-[12.5px] font-medium cursor-pointer transition-colors ${
                      i === highlight ? "bg-white/[0.08] text-white" : isSelected ? "text-white" : "text-white/65"
                    }`}
                  >
                    <span className="truncate">{o.label === "" || o.label == null ? "—" : o.label}</span>
                    {isSelected && <Icon name="check" className="w-3.5 h-3.5 flex-shrink-0 text-white/70" />}
                  </div>
                )
              })}
            </motion.div>
          )}
        </AnimatePresence>,
        document.body
      )}
    </div>
  )
}

export function Checkbox({ checked, onToggle, label }) {
  return (
    <div onClick={onToggle} className="flex items-center gap-[10px] cursor-pointer select-none">
      <div
        className={`w-[18px] h-[18px] rounded-[5px] border text-accent-text flex items-center justify-center text-[11px] font-bold flex-shrink-0 ${
          checked ? "bg-accent border-accent" : "bg-transparent border-white/30"
        }`}
      >
        {checked ? <Icon name="check" className="w-3 h-3" /> : ""}
      </div>
      <span className="text-[13px] font-medium text-white/80">{label}</span>
    </div>
  )
}

/* Muted gray tones — the expanded details area stays quiet so the primary
   action button is the only bright element. */
function statVisuals(pct) {
  if (pct < 30) return { fill: "bg-accent/30", value: "text-white/50", warn: true }
  if (pct < 70) return { fill: "bg-accent/40", value: "text-white/60", warn: false }
  return { fill: "bg-accent/50", value: "text-white/70", warn: false }
}

function StatCell({ icon, label, value, lowLabel = "Low" }) {
  const pct = Math.max(0, Math.min(100, Math.round(value ?? 0)))
  const tone = statVisuals(pct)

  return (
    <div className="flex flex-col gap-2.5 px-4 py-3.5">
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-2.5 min-w-0">
          <div className="w-9 h-9 rounded-[10px] border border-white/[0.10] bg-white/[0.05] text-white/45 flex items-center justify-center flex-shrink-0">
            <Icon name={icon} className="w-[18px] h-[18px]" strokeWidth={1.75} />
          </div>
          <div className="flex flex-col min-w-0">
            <span className="text-[11.5px] font-medium text-white/50 truncate">{label}</span>
            {tone.warn && (
              <span className="text-[10px] font-medium text-white/40 mt-0.5 flex items-center gap-1">
                <Icon name="wrench" className="w-3 h-3" strokeWidth={1.75} />
                {lowLabel}
              </span>
            )}
          </div>
        </div>
        <span className={`font-mono text-[16px] font-semibold leading-none tabular-nums ${tone.value}`}>{pct}%</span>
      </div>

      <div className="h-2 bg-black/25 border border-white/[0.06] rounded-full overflow-hidden">
        <motion.div
          className={`h-full rounded-full ${tone.fill}`}
          initial={{ width: 0 }}
          animate={{ width: `${pct}%` }}
          transition={{ duration: 0.45, ease: "easeOut" }}
        />
      </div>
    </div>
  )
}

/** Label / value line in the expanded details area (full row width). */
export function DetailRow({ label, children, mono }) {
  return (
    <div className="flex items-center justify-between gap-3 px-5 py-[11px] text-[12.5px]">
      <span className="text-white/50">{label}</span>
      <span className={`font-medium text-white/65 ${mono ? "font-mono" : ""}`}>{children}</span>
    </div>
  )
}

/** Fuel / engine / body condition strip for expanded vehicle details.
    Spans the full width of its container — one connected band, not cards. */
export function VehicleStatsPanel({ fuel, engine, body, labels, className = "" }) {
  const lowLabel = labels.low || "Low"
  return (
    <div className={`grid grid-cols-3 divide-x divide-white/[0.06] ${className}`}>
      <StatCell icon="fuel" label={labels.fuel} value={fuel} lowLabel={lowLabel} />
      <StatCell icon="engine" label={labels.engine} value={engine} lowLabel={lowLabel} />
      <StatCell icon="body" label={labels.body} value={body} lowLabel={lowLabel} />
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

/** Modal shell: plain dark overlay (no backdrop-filter — FiveM CEF constraint).

    Renders through a portal into the app root so the dialog is sized against
    the viewport, never against the panel that opened it (panels are
    overflow-hidden and would clip a tall dialog). The app root — not
    document.body — is the target so nex:hide still hides open dialogs. */
export function Modal({ open, onClose, title, width = 400, children, footer }) {
  // Escape closes only this dialog, not the panel behind it. Capture phase so
  // the app-level close handler never sees the event; an open Select dropdown
  // is above the dialog and gets to handle Escape first.
  useEffect(() => {
    if (!open) return
    const onKey = (e) => {
      if (e.key !== "Escape") return
      if (document.querySelector("[data-nex-select-menu]")) return
      e.stopPropagation()
      if (onClose) onClose()
    }
    window.addEventListener("keydown", onKey, true)
    return () => window.removeEventListener("keydown", onKey, true)
  }, [open, onClose])

  return createPortal(
    <AnimatePresence>
      {open && (
        <motion.div
          className="absolute inset-0 bg-black/[0.72] flex items-center justify-center z-[100] p-6"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.14 }}
          onMouseDown={(e) => {
            if (e.target === e.currentTarget && onClose) onClose()
          }}
        >
          <motion.div
            className="bg-modal border border-white/[0.12] rounded-[14px] flex flex-col overflow-hidden shadow-[0_30px_90px_rgba(0,0,0,0.85)] max-h-full"
            style={{ width, maxWidth: "100%" }}
            initial={{ opacity: 0, scale: 0.97 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.97 }}
            transition={{ duration: 0.16, ease: "easeOut" }}
          >
            <div className="flex items-center justify-between px-5 py-4 border-b border-white/[0.08] flex-shrink-0">
              <span className="text-[15px] font-semibold">{title}</span>
              <CloseButton small onClick={onClose} />
            </div>
            <div className="px-5 py-[18px] flex flex-col gap-4 overflow-y-auto min-h-0">{children}</div>
            {footer && (
              <div className="flex flex-row-reverse flex-wrap items-center justify-start gap-2.5 px-5 py-4 border-t border-white/[0.08] bg-white/[0.02] flex-shrink-0">
                {footer}
              </div>
            )}
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>,
    document.getElementById("nex-app-root") ?? document.body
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
          className={`${positionClass} bg-accent text-accent-text text-[12.5px] font-semibold px-[18px] py-[10px] rounded-[10px] shadow-[0_8px_30px_rgba(0,0,0,0.6)] z-[200] pointer-events-none max-w-[min(90vw,420px)] text-center leading-snug`}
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
          <div className="w-[34px] h-[34px] bg-white/[0.06] border border-white/[0.12] rounded-[10px] flex items-center justify-center text-white/85">
            {typeof headerIcon === "string" ? <span className="text-[14px] font-semibold">{headerIcon}</span> : headerIcon}
          </div>
          <div className="text-[17px] font-semibold">{title}</div>
        </div>
        <CloseButton onClick={onClose} />
      </div>

      {children}

      <div className="flex items-center justify-between px-5 py-3.5 border-t border-white/[0.08] bg-white/[0.02] flex-shrink-0">
        <span className="text-[12.5px] font-medium text-white/60">{footerLeft}</span>
        <div className="flex items-center gap-[7px] text-[11.5px] text-white/40">
          <span className="font-mono text-[10px] border border-white/[0.18] rounded px-1.5 py-0.5 text-white/65">ESC</span>
          <span>Close</span>
        </div>
      </div>

    </motion.div>
  )
}
