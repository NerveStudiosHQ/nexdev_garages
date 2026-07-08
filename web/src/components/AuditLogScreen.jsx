import React, { useMemo, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT } from "../lib/format"
import { Panel, OutlineButton, EmptyState, Select } from "./ui"
import { Icon } from "./icons"

const ACTION_ACCENT = {
  store: "text-white/80",
  takeout: "text-white/80",
  transfer_garage: "text-sky-200/90",
  transfer_player: "text-sky-200/90",
  repair: "text-emerald-200/90",
  share_add: "text-violet-200/90",
  share_remove: "text-violet-200/80",
  sell: "text-amber-200/90",
  auto_impound: "text-orange-200/90",
  import_garages: "text-white/70",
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
      "nex:auditLog:refresh",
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
      <div className="flex items-center gap-[10px] px-5 py-[14px] border-b border-white/[0.06] flex-shrink-0">
        <div className="flex items-center gap-[10px] flex-1 min-w-0 bg-white/5 border border-white/10 rounded-[10px] px-[14px] h-10 focus-within:border-white/30 transition-colors">
          <Icon name="search" className="w-4 h-4 text-white/40 flex-shrink-0" />
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={t("garageLogSearch")}
            className="bg-transparent border-none text-white font-sans text-[13.5px] font-medium w-full"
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

      <div className="flex items-center gap-[10px] px-5 py-[12px] border-b border-white/[0.06] bg-white/[0.015] flex-shrink-0">
        <div className="flex items-center gap-[10px] flex-1 min-w-0 bg-white/5 border border-white/10 rounded-[10px] px-[14px] h-10 focus-within:border-white/30 transition-colors">
          <span className="text-[11px] font-bold uppercase tracking-wider text-white/40 flex-shrink-0">
            {t("vehiclePlate")}
          </span>
          <input
            value={plateFilter}
            onChange={(e) => setPlateFilter(e.target.value.toUpperCase())}
            onKeyDown={onPlateKey}
            placeholder={t("garageLogPlateFilter")}
            className="bg-transparent border-none text-white font-mono text-[13px] font-semibold w-full uppercase"
          />
        </div>
        <OutlineButton
          small
          onClick={() => refresh(plateFilter, actionFilter)}
          className={busy ? "opacity-40 pointer-events-none" : ""}
        >
          {t("garageLogRefresh")}
        </OutlineButton>
        {(plateFilter || actionFilter !== "all") && (
          <OutlineButton
            small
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

      <div className="flex-1 overflow-y-auto min-h-0 flex flex-col">
        {filtered.map((entry) => {
          const expanded = expandedId === entry.id
          return (
            <div key={entry.id} className="border-b border-white/5 flex-shrink-0">
              <div
                onClick={() => setExpandedId(expanded ? null : entry.id)}
                className={`flex items-center gap-[14px] px-5 py-[14px] cursor-pointer transition-colors hover:bg-white/[0.04] ${
                  expanded ? "bg-white/[0.04]" : ""
                }`}
              >
                <div className="flex flex-col gap-[7px] flex-1 min-w-0">
                  <div className="flex items-center gap-2 min-w-0">
                    <span
                      className={`inline-flex items-center h-[21px] px-[8px] text-[11px] font-semibold border border-white/[0.14] rounded-[6px] whitespace-nowrap capitalize ${
                        ACTION_ACCENT[entry.action] || "text-white/70"
                      }`}
                    >
                      {actionLabel(t, entry.action)}
                    </span>
                    {entry.plate && (
                      <span className="inline-flex items-center h-[21px] px-[7px] font-mono text-[11px] font-semibold text-black bg-white rounded-[6px] whitespace-nowrap">
                        {entry.plate}
                      </span>
                    )}
                  </div>
                  <div className="flex items-center gap-2 text-[12px] text-white/45 font-medium min-w-0">
                    <span className="truncate">{entry.actorName || "—"}</span>
                    {entry.garageId ? (
                      <>
                        <span className="text-white/25">·</span>
                        <span className="truncate">{entry.garageId}</span>
                      </>
                    ) : null}
                  </div>
                </div>

                <div className="flex flex-col items-end gap-1 flex-shrink-0">
                  <span className="text-[12px] font-medium text-white/55 whitespace-nowrap">
                    {entry.createdAt ? fmt.dateTime(entry.createdAt) : "—"}
                  </span>
                  {(entry.detailRows?.length > 0 || entry.detailRaw) && (
                    <span className="text-[11px] text-white/35">{expanded ? "▲" : "▼"}</span>
                  )}
                </div>
              </div>

              {expanded && (entry.detailRows?.length > 0 || entry.detailRaw) && (
                <div className="px-5 pb-4 pt-0">
                  <div className="rounded-[10px] border border-white/[0.08] bg-white/[0.02] px-3 py-1 divide-y divide-white/[0.05]">
                    {(entry.detailRows || []).map((row) => (
                      <div key={row.key} className="flex justify-between gap-3 text-[12.5px] py-2">
                        <span className="text-white/45 font-medium">{detailLabel(t, row.key)}</span>
                        <span className="font-mono font-semibold text-white/80 text-right break-all">
                          {row.value}
                        </span>
                      </div>
                    ))}
                    {(!entry.detailRows || entry.detailRows.length === 0) && entry.detailRaw && (
                      <div className="text-[12px] text-white/55 font-mono py-2 break-all">{entry.detailRaw}</div>
                    )}
                  </div>
                </div>
              )}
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
