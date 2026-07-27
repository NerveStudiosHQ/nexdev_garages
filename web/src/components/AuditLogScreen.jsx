import React, { useMemo, useState } from "react"
import { motion, AnimatePresence } from "motion/react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT } from "../lib/format"
import { Panel, OutlineButton, EmptyState, Select } from "./ui"
import { Icon } from "./icons"

/* Action chips carry the only colour in the log, so the eye can scan by kind.
   Each entry is a full pill skin (bg + text + border) rather than a bare text
   colour — on the card surface a tinted word alone reads as an accident. */
const ACTION_ACCENT = {
  store: "bg-ox-elevated text-ox-subtle border-ox-border-light",
  takeout: "bg-ox-elevated text-ox-subtle border-ox-border-light",
  transfer_garage: "bg-sky-500/12 text-sky-300 border-sky-400/35",
  transfer_player: "bg-sky-500/12 text-sky-300 border-sky-400/35",
  repair: "bg-emerald-500/12 text-emerald-300 border-emerald-400/35",
  share_add: "bg-violet-500/12 text-violet-300 border-violet-400/35",
  share_remove: "bg-violet-500/10 text-violet-300/80 border-violet-400/25",
  sell: "bg-amber-500/12 text-amber-300 border-amber-400/35",
  auto_impound: "bg-orange-500/12 text-orange-300 border-orange-400/35",
  import_garages: "bg-ox-elevated text-ox-muted border-ox-border-light",
}

function actionLabel(t, action) {
  const key = `logAction_${action}`
  const labeled = t(key)
  return labeled === key ? action.replace(/_/g, " ") : labeled
}

function detailLabel(t, key) {
  const localeKey = `logDetail_${key}`
  const labeled = t(localeKey)
  return labeled === localeKey ? key : labeled
}

export default function AuditLogScreen({ data, onClose, flash }) {
  const t = makeT(data.locale)
  const fmt = makeFormatters(data.format)

  const [entries, setEntries] = useState(data.entries || [])
  const [plateFilter, setPlateFilter] = useState(data.plateFilter || "")
  const [actionFilter, setActionFilter] = useState(data.actionFilter || "all")
  const [search, setSearch] = useState("")
  const [expandedId, setExpandedId] = useState(null)
  const [busy, setBusy] = useState(false)

  const actions = data.actions || []

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase()
    if (!q) return entries
    return entries.filter((e) => {
      const hay = [
        e.plate,
        e.action,
        e.actorName,
        e.garageId,
        e.detailRaw,
        ...(e.detailRows || []).map((r) => `${r.key} ${r.value}`),
      ]
        .join(" ")
        .toLowerCase()
      return hay.includes(q)
    })
  }, [entries, search])

  const refresh = async (nextPlate = plateFilter, nextAction = actionFilter) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui(
      "nexdev_garages:nui:audit-log-refresh",
      {
        plate: (nextPlate || "").trim(),
        action: nextAction === "all" ? "" : nextAction,
      },
      { ok: true, data: { entries: entries, actions, plateFilter: nextPlate, actionFilter: nextAction, maxRows: data.maxRows } }
    )
    setBusy(false)

    if (resp.ok && resp.data) {
      setEntries(resp.data.entries || [])
      setPlateFilter(resp.data.plateFilter || "")
      setActionFilter(resp.data.actionFilter || "all")
      setExpandedId(null)
    } else if (resp.notice) {
      flash(resp.notice)
    }
  }

  const onPlateKey = (e) => {
    if (e.key === "Enter") refresh(plateFilter, actionFilter)
  }

  return (
    <Panel
      icon={<Icon name="list" className="w-[18px] h-[18px]" />}
      title={t("garageLogTitle")}
      onClose={onClose}
      footerLeft={`${filtered.length} / ${data.maxRows || entries.length} ${t("garageLogEntries")}`}
    >
      {/* Filters — same toolbar strip as GarageScreen */}
      <div className="shrink-0 flex items-center gap-2.5 px-5 py-3.5 bg-ox-surface border-b border-ox-border">
        <div className="relative flex-1 min-w-0">
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={t("garageLogSearch")}
            className="ox-input-slim !pl-9"
          />
          <Icon
            name="search"
            className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none text-ox-dim"
          />
        </div>
        <Select
          className="w-[170px] flex-shrink-0"
          value={actionFilter}
          onChange={(v) => {
            setActionFilter(v)
            refresh(plateFilter, v)
          }}
        >
          <option value="all">{t("garageLogAllActions")}</option>
          {actions.map((a) => (
            <option key={a} value={a}>
              {actionLabel(t, a)}
            </option>
          ))}
        </Select>
      </div>

      {/* Same surface as the search strip above so the field's darker chrome
          actually reads as inset — on bg-ox-bg the input matched its own row. */}
      <div className="shrink-0 flex items-center gap-2.5 px-5 py-3 bg-ox-surface border-b border-ox-border">
        {/* Built like the search field rather than carrying an inline label:
            the placeholder already says "plate", so a "Vehicle Plate" prefix
            just crowded the box with near-duplicate text. */}
        <div className="relative flex-1 min-w-0">
          <input
            value={plateFilter}
            onChange={(e) => setPlateFilter(e.target.value.toUpperCase())}
            onKeyDown={onPlateKey}
            placeholder={t("garageLogPlateFilter")}
            // Value is mono (it's a plate code); the placeholder is prose, so it
            // stays in the UI face — a monospaced sentence reads as clunky.
            className="ox-input-slim !pl-9 !pr-9 font-mono font-bold placeholder:font-sans placeholder:font-normal"
          />
          <Icon
            name="car"
            className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none text-ox-dim"
          />
          {plateFilter.length > 0 && (
            <button
              type="button"
              onClick={() => {
                setPlateFilter("")
                refresh("", actionFilter)
              }}
              aria-label={t("garageLogClear")}
              className="absolute right-2 top-1/2 -translate-y-1/2 w-6 h-6 rounded-md flex items-center justify-center text-ox-dim hover:text-accent hover:bg-ox-elevated transition-colors"
            >
              <Icon name="close" className="w-3 h-3" />
            </button>
          )}
        </div>
        <OutlineButton size="toolbar" onClick={() => refresh(plateFilter, actionFilter)} disabled={busy}>
          {t("garageLogRefresh")}
        </OutlineButton>
        {(plateFilter || actionFilter !== "all") && (
          <OutlineButton
            size="toolbar"
            muted
            onClick={() => {
              setPlateFilter("")
              setActionFilter("all")
              setSearch("")
              refresh("", "all")
            }}
          >
            {t("garageLogClear")}
          </OutlineButton>
        )}
      </div>

      <div className="ox-body ox-stack flex-1 min-h-0 overflow-y-auto px-4 py-3.5 gap-2">
        {filtered.map((entry, i) => {
          const expanded = expandedId === entry.id
          const hasDetail = entry.detailRows?.length > 0 || entry.detailRaw
          return (
            <div
              key={entry.id}
              style={{ animationDelay: `${Math.min(i, 12) * 18}ms` }}
              className={`ox-card animate-rise overflow-hidden ${expanded ? "is-active" : ""}`}
            >
              <div
                onClick={() => hasDetail && setExpandedId(expanded ? null : entry.id)}
                className={`flex items-center gap-3.5 px-4 py-3 ${hasDetail ? "cursor-pointer" : "cursor-default"}`}
              >
                <div className="flex flex-col gap-[7px] flex-1 min-w-0">
                  <div className="flex items-center gap-1.5 min-w-0 flex-wrap">
                    <span
                      className={`inline-flex items-center h-[22px] px-[8px] text-[11px] font-bold border rounded-[6px] whitespace-nowrap capitalize ${
                        ACTION_ACCENT[entry.action] || "bg-ox-elevated text-ox-muted border-ox-border-light"
                      }`}
                    >
                      {actionLabel(t, entry.action)}
                    </span>
                    {entry.plate && <span className="ox-plate">{entry.plate}</span>}
                  </div>
                  <div className="flex items-center gap-2 text-[12px] text-ox-muted font-medium min-w-0">
                    <span className="truncate">{entry.actorName || "—"}</span>
                    {entry.garageId ? (
                      <>
                        <span className="text-ox-dim">·</span>
                        <span className="truncate">{entry.garageId}</span>
                      </>
                    ) : null}
                  </div>
                </div>

                <div className="flex items-center gap-2.5 flex-shrink-0">
                  <span className="font-mono text-[11.5px] font-semibold text-ox-muted whitespace-nowrap tabular-nums">
                    {entry.createdAt ? fmt.dateTime(entry.createdAt) : "—"}
                  </span>
                  {hasDetail && (
                    <motion.span
                      className="text-ox-dim inline-flex"
                      animate={{ rotate: expanded ? 180 : 0 }}
                      transition={{ duration: 0.18 }}
                    >
                      <Icon name="chevron-down" className="w-3 h-3" />
                    </motion.span>
                  )}
                </div>
              </div>

              <AnimatePresence initial={false}>
                {expanded && hasDetail && (
                  <motion.div
                    initial={{ height: 0, opacity: 0 }}
                    animate={{ height: "auto", opacity: 1 }}
                    exit={{ height: 0, opacity: 0 }}
                    transition={{ duration: 0.18, ease: "easeOut" }}
                    className="overflow-hidden"
                  >
                    <div className="bg-ox-bg border-t border-ox-border px-4 divide-y divide-ox-border">
                      {(entry.detailRows || []).map((row) => (
                        <div key={row.key} className="flex justify-between gap-3 text-[12.5px] py-2.5">
                          <span className="text-ox-muted font-medium flex-shrink-0">{detailLabel(t, row.key)}</span>
                          <span className="font-mono font-bold text-ox-subtle text-right break-all">{row.value}</span>
                        </div>
                      ))}
                      {(!entry.detailRows || entry.detailRows.length === 0) && entry.detailRaw && (
                        <div className="text-[12px] text-ox-muted font-mono py-2.5 break-all">{entry.detailRaw}</div>
                      )}
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>
          )
        })}

        {filtered.length === 0 && (
          <EmptyState
            icon={search.trim() || plateFilter ? "search" : "list"}
            title={t("garageLogEmpty")}
            description={
              search.trim() || plateFilter || actionFilter !== "all"
                ? t("garageLogEmptyHint")
                : undefined
            }
          />
        )}
      </div>
    </Panel>
  )
}
