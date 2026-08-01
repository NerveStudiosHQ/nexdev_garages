import React, { useEffect, useRef, useState } from "react"
import { createPortal } from "react-dom"
import { motion, AnimatePresence } from "motion/react"
import { Icon } from "./icons"

/* Shared primitives built on the ox-* design system in index.css — the same
   layered-surface language as nexdev_dealerships.

   Surface ladder: void #0b0c0d · chrome #141517 · panel #1a1b1e ·
                   card #25262b · raised #2c2e33 · active #373a40

   Sizing scale (keep consistent everywhere):
   - standalone controls / inputs / header buttons: h-10 (40px), rounded-[8px]
   - in-row / in-list actions: h-9 (36px) via *-slim, h-7 (28px) via *-mini
   - icon buttons: 34px square (40px for the -lg variant)
   - plate badges: h-[22px], rounded-[6px]

   SIZING RULE: the page is zoomed to a 1920x1080 design space by lib/scale.js,
   so `vh`/`vw` do NOT describe this coordinate system — they still resolve
   against the real viewport. Size everything in design pixels or percentages. */

/* Button sizes. Each variant emits exactly ONE height class — never combine a
   size prop with a height in className, because both would carry `!important`
   and the winner would be decided by Tailwind's output order rather than by
   the order they appear on the element.
     md      standalone actions, modal footers        40px
     sm      inside a list row or an expanded card    36px
     toolbar filter strips, next to an h-10 input     40px, tighter/smaller text */
const BTN_SIZE = {
  md: "!h-10 !px-5 !text-[13.5px]",
  sm: "!h-9 !px-3.5 !text-[13px]",
  toolbar: "!h-10 !px-4 !text-[13px]",
}
const sizeOf = (size, small) => BTN_SIZE[size] || (small ? BTN_SIZE.sm : BTN_SIZE.md)

export function PrimaryButton({ children, onClick, className = "", size, small, disabled }) {
  return (
    <button
      type="button"
      onClick={disabled ? undefined : onClick}
      disabled={disabled}
      className={`ox-btn-primary ${sizeOf(size, small)} ${className}`}
    >
      {children}
    </button>
  )
}

export function OutlineButton({ children, onClick, muted, size, small, className = "", disabled }) {
  return (
    <button
      type="button"
      onClick={disabled ? undefined : onClick}
      disabled={disabled}
      className={`ox-btn ${sizeOf(size, small)} ${muted ? "!font-medium" : ""} ${className}`}
    >
      {children}
    </button>
  )
}

export function DangerButton({ children, onClick, size, small, className = "", disabled }) {
  return (
    <button
      type="button"
      onClick={disabled ? undefined : onClick}
      disabled={disabled}
      className={`ox-btn-danger ${sizeOf(size, small)} ${className}`}
    >
      {children}
    </button>
  )
}

/** Joined row of related actions: one bordered container, hairline dividers
    between items. Set the height on the group (e.g. className="h-9"). */
export function ActionGroup({ children, className = "" }) {
  return <div className={`ox-group ${className}`}>{children}</div>
}

export function GroupButton({ children, onClick, disabled, className = "" }) {
  return (
    <button
      type="button"
      onClick={disabled ? undefined : onClick}
      disabled={disabled}
      className={`ox-group-btn ${className}`}
    >
      {children}
    </button>
  )
}

export function CloseButton({ onClick, small }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label="Close"
      className={`ox-icon-btn ${small ? "!w-[30px] !h-[30px] !rounded-[8px]" : ""}`}
    >
      <Icon name="close" className="w-3.5 h-3.5" />
    </button>
  )
}

export function Field({ label, hint, children }) {
  return (
    <div className="flex flex-col gap-[7px]">
      <span className="ox-label">{label}</span>
      {children}
      {hint && <span className="ox-hint">{hint}</span>}
    </div>
  )
}

export function TextInput({ value, onChange, placeholder, mono, onKeyDown, disabled, className = "" }) {
  return (
    <input
      value={value}
      onChange={(e) => onChange(e.target.value)}
      onKeyDown={onKeyDown}
      placeholder={placeholder}
      disabled={disabled}
      className={`ox-input-slim ${mono ? "font-mono" : ""} ${className}`}
    />
  )
}

/** Read-only value box — plate strips, computed totals, resolved names. */
export function Readout({ children, mono, className = "" }) {
  return <div className={`ox-readout ${mono ? "font-mono" : ""} ${className}`}>{children}</div>
}

/** Custom themed dropdown. Keeps the native-select API — pass <option> children,
    onChange receives the option's value as a string. The menu renders through a
    portal so it never gets clipped by panel/modal overflow. */
export function Select({ value, onChange, children, className = "", disabled }) {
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
      if (action === "nexdev_garages:nui:hide" || action === "nexdev_garages:nui:close") setOpen(false)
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
        onClick={() => {
          if (disabled) return
          open ? setOpen(false) : openMenu()
        }}
        className={`ox-input-slim flex items-center justify-between gap-2 cursor-pointer select-none ${
          open ? "!border-accent/55" : ""
        } ${disabled ? "opacity-50 cursor-not-allowed" : ""}`}
      >
        <span className={`truncate ${shown && shown.value !== "" ? "text-ox-subtle" : "text-ox-dim"}`}>
          {shown?.label ?? "—"}
        </span>
        <motion.span
          className="text-ox-dim inline-flex flex-shrink-0"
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
              data-nexdev-select-menu
              className="fixed z-[500] max-h-[240px] overflow-y-auto bg-ox-surface border border-ox-border-light rounded-[9px] shadow-[0_0_0_1px_rgba(0,0,0,0.5),0_18px_50px_-10px_rgba(0,0,0,0.8)] py-[5px]"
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
                      i === highlight
                        ? "bg-ox-elevated text-white"
                        : isSelected
                          ? "text-ox-subtle"
                          : "text-ox-muted"
                    }`}
                  >
                    <span className="truncate">{o.label === "" || o.label == null ? "—" : o.label}</span>
                    {isSelected && <Icon name="check" className="w-3.5 h-3.5 flex-shrink-0 text-accent" />}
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
        className={`w-[18px] h-[18px] rounded-[5px] border flex items-center justify-center flex-shrink-0 transition-colors ${
          checked
            ? "bg-accent border-accent text-accent-text"
            : "bg-ox-card border-ox-border-light text-transparent"
        }`}
      >
        <Icon name="check" className="w-3 h-3" />
      </div>
      <span className="text-[13px] font-medium text-ox-subtle">{label}</span>
    </div>
  )
}

/* Condition meters stay quiet — the accent is reserved for the primary action,
   so a full bar reads as neutral and only a low one picks up warning colour. */
function statVisuals(pct) {
  if (pct < 30) return { fill: "bg-red-400/70", value: "text-red-300", warn: true }
  if (pct < 70) return { fill: "bg-amber-400/70", value: "text-amber-300", warn: false }
  return { fill: "bg-accent/70", value: "text-ox-subtle", warn: false }
}

function StatCell({ icon, label, value, lowLabel = "Low" }) {
  const pct = Math.max(0, Math.min(100, Math.round(value ?? 0)))
  const tone = statVisuals(pct)

  return (
    <div className="flex flex-col gap-2 px-4 py-3">
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-2 min-w-0">
          {/* 28px badge with a 14px glyph — same 1:2 ratio as before, just
              scaled down. The badge is the tallest thing in this row, so its
              height sets the band's height. */}
          <div className="w-7 h-7 rounded-[7px] border border-ox-border-light bg-ox-card text-ox-muted flex items-center justify-center flex-shrink-0">
            <Icon name={icon} className="w-3.5 h-3.5" strokeWidth={1.75} />
          </div>
          <div className="flex flex-col min-w-0">
            <span className="text-[11.5px] font-semibold text-ox-muted truncate">{label}</span>
            {tone.warn && (
              <span className="text-[10px] font-medium text-red-300/80 mt-0.5 flex items-center gap-1">
                <Icon name="wrench" className="w-3 h-3" strokeWidth={1.75} />
                {lowLabel}
              </span>
            )}
          </div>
        </div>
        <span className={`font-mono text-[16px] font-bold leading-none tabular-nums ${tone.value}`}>{pct}%</span>
      </div>

      <div className="ox-stat-bar">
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

/** Compact key/value grid for short spec values ("Level 2", "Stock", "1240 km").

    Replaces a stack of full-width label/value rows: seven of those is seven
    ~50px bands of mostly empty space, where the same seven facts fit in three
    rows here. Stacks the label over the value so each cell stays narrow.

    Hairlines come from `gap-px` over a border-coloured background rather than
    divide-x/divide-y, which is what gets the lines right on BOTH axes when the
    final row is short.

    A short final row stretches to fill instead of leaving blank cells: the
    track count is lcm(1..columns) so any row size divides it evenly, and each
    cell spans base/(items in its row). Seven items over three columns becomes
    3 + 3 + 1-full-width rather than 3 + 3 + 1-and-two-holes.

    Pass `items` as label/value objects; falsy entries are dropped, so callers
    can inline their conditionals. */
const lcm2 = (a, b) => {
  let [x, y] = [a, b]
  while (y) [x, y] = [y, x % y]
  return (a * b) / x
}

export function SpecGrid({ items, columns = 3, className = "" }) {
  const list = (items || []).filter(Boolean)
  if (!list.length) return null

  // Track count that every possible last-row size divides evenly.
  let base = 1
  for (let n = 1; n <= columns; n++) base = lcm2(base, n)

  const fullRows = Math.floor(list.length / columns)
  const lastRowCount = list.length % columns

  return (
    <div
      className={`grid gap-px bg-ox-border ${className}`}
      style={{ gridTemplateColumns: `repeat(${base}, minmax(0, 1fr))` }}
    >
      {list.map((item, i) => {
        const inLastPartialRow = lastRowCount > 0 && i >= fullRows * columns
        const span = base / (inLastPartialRow ? lastRowCount : columns)
        return (
          <div
            key={item.key ?? i}
            className="bg-ox-bg flex flex-col gap-1 min-w-0 px-4 py-2.5"
            style={{ gridColumn: `span ${span}` }}
          >
            <span className="text-[11.5px] font-medium text-ox-muted truncate">{item.label}</span>
            <span
              className={`text-[13.5px] font-bold text-ox-subtle truncate ${item.mono ? "font-mono tabular-nums" : ""}`}
            >
              {item.value}
            </span>
          </div>
        )
      })}
    </div>
  )
}

/** Fuel / engine / body condition strip for expanded vehicle details.
    Spans the full width of its container — one connected band, not cards. */
export function VehicleStatsPanel({ fuel, engine, body, labels, className = "" }) {
  const lowLabel = labels.low || "Low"
  return (
    <div className={`grid grid-cols-3 divide-x divide-ox-border ${className}`}>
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
      <div className="flex justify-between text-[11.5px] font-medium text-ox-muted">
        <span>{label}</span>
        <span className="font-mono text-ox-subtle tabular-nums">{pct}%</span>
      </div>
      <div className="ox-stat-bar">
        <motion.div
          className="ox-stat-bar-fill"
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
    the design space, never against the panel that opened it (panels are
    overflow-hidden and would clip a tall dialog). The app root — not
    document.body — is the target so nexdev_garages:nui:hide still hides open dialogs. */
export function Modal({ open, onClose, title, subtitle, icon, width = 400, children, footer }) {
  // Escape closes only this dialog, not the panel behind it. Capture phase so
  // the app-level close handler never sees the event; an open Select dropdown
  // is above the dialog and gets to handle Escape first.
  useEffect(() => {
    if (!open) return
    const onKey = (e) => {
      if (e.key !== "Escape") return
      if (document.querySelector("[data-nexdev-select-menu]")) return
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
          className="absolute inset-0 bg-black/[0.55] flex items-center justify-center z-[100] p-6"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.14 }}
          onMouseDown={(e) => {
            if (e.target === e.currentTarget && onClose) onClose()
          }}
        >
          <motion.div
            className="ox-panel ox-window flex flex-col max-h-full"
            style={{ width, maxWidth: "100%" }}
            initial={{ opacity: 0, scale: 0.97, y: 6 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.97, y: 6 }}
            transition={{ duration: 0.16, ease: "easeOut" }}
          >
            <div className="ox-head flex items-center justify-between gap-3 px-5 py-4 flex-shrink-0">
              <div className="flex items-center gap-3 min-w-0">
                {icon && (
                  <div className="w-[34px] h-[34px] rounded-[9px] bg-ox-card border border-ox-border-light flex items-center justify-center text-ox-muted flex-shrink-0">
                    <Icon name={icon} className="w-[17px] h-[17px]" />
                  </div>
                )}
                <div className="ox-titles">
                  <span className="ox-title !text-[16px]">{title}</span>
                  {subtitle && <span className="ox-subtitle !text-[12.5px]">{subtitle}</span>}
                </div>
              </div>
              <CloseButton small onClick={onClose} />
            </div>

            <div className="ox-body ox-stack px-5 py-[18px] gap-4 overflow-y-auto min-h-0">{children}</div>

            {footer && (
              <div className="ox-foot flex flex-row-reverse flex-wrap items-center justify-start gap-2.5 px-5 py-4 flex-shrink-0">
                {footer}
              </div>
            )}
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>,
    document.getElementById("nexdev-app-root") ?? document.body
  )
}

/** Screen-level toast (notices from flash / NUI events). */
export function Toast({ notice, position = "top-center" }) {
  const positionClass =
    position === "top-right" ? "fixed top-6 right-6" : "fixed top-6 left-1/2 -translate-x-1/2"

  const motionX = position === "top-right" ? 0 : "-50%"

  return (
    <AnimatePresence>
      {notice && (
        <motion.div
          key={notice.key}
          className={`${positionClass} bg-accent text-accent-text text-[12.5px] font-bold px-[18px] py-[10px] rounded-[9px] shadow-[0_0_0_1px_rgba(0,0,0,0.5),0_12px_34px_-8px_rgba(0,0,0,0.75)] z-[200] pointer-events-none max-w-[420px] text-center leading-snug`}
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
    <div className="flex-1 flex flex-col items-center justify-center px-8 py-12 min-h-[300px]">
      <div className="ox-empty w-full max-w-[360px]">
        <div className="ox-empty-icon">
          <Icon name={icon} className="w-6 h-6" />
        </div>
        <p className="ox-empty-title">{title}</p>
        {description && <p className="ox-empty-desc">{description}</p>}
      </div>
    </div>
  )
}

/** 640-wide window frame with head + foot chrome, matching the dealership's
    panel language. Height is a design-pixel value (see the SIZING RULE at the
    top of this file) — never a vh, which the page zoom would misresolve. */
export function Panel({ icon, title, subtitle, onClose, footerLeft, closeLabel = "Close", children }) {
  return (
    <motion.div
      className="ox-panel ox-window w-[640px] min-w-[640px] flex flex-col relative"
      style={{ height: 860 }}
      initial={{ opacity: 0, scale: 0.98, y: 8 }}
      animate={{ opacity: 1, scale: 1, y: 0 }}
      exit={{ opacity: 0, scale: 0.98, y: 8 }}
      transition={{ duration: 0.18, ease: "easeOut" }}
    >
      <div className="ox-head flex items-center justify-between gap-3 px-5 py-4 flex-shrink-0">
        <div className="flex items-center gap-3 min-w-0">
          <div className="w-[38px] h-[38px] bg-ox-card border border-ox-border-light rounded-[10px] flex items-center justify-center text-accent flex-shrink-0">
            {typeof icon === "string" ? (
              <span className="text-[14px] font-bold">{icon}</span>
            ) : (
              (icon ?? <Icon name="garage" className="w-[18px] h-[18px]" />)
            )}
          </div>
          <div className="ox-titles">
            <span className="ox-title !text-[18px]">{title}</span>
            {subtitle && <span className="ox-subtitle">{subtitle}</span>}
          </div>
        </div>
        <CloseButton onClick={onClose} />
      </div>

      {children}

      <div className="ox-foot flex items-center justify-between gap-3 px-5 py-3 flex-shrink-0">
        {/* min-w-0 so a long metadata run ellipsizes inside this side rather
            than pushing the Esc affordance off the panel. */}
        <div className="flex items-center gap-1.5 min-w-0 text-[12.5px] font-semibold text-ox-muted tabular-nums">
          {footerLeft}
        </div>
        <button
          type="button"
          onClick={onClose}
          className="inline-flex items-center gap-2 flex-shrink-0 text-[12.5px] font-semibold text-ox-dim hover:text-accent transition-colors"
        >
          <span className="ox-kbd !h-[22px] !min-w-[34px] !text-[11px]">Esc</span>
          {closeLabel}
        </button>
      </div>
    </motion.div>
  )
}
