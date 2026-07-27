import React, { useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT, initials } from "../lib/format"
import { Panel, PrimaryButton, OutlineButton, Modal, Select, Checkbox, EmptyState } from "./ui"
import { Icon } from "./icons"

export default function SpawnerScreen({ data, onClose, flash }) {
  const { garageLabel, garageId, vehicles, locale, format } = data
  const t = makeT(locale)
  const fmt = makeFormatters(format)

  const [search, setSearch] = useState("")
  const [setupFor, setSetupFor] = useState(null) // { vehicle, liveries, extras }
  const [busy, setBusy] = useState(false)

  const filtered = vehicles.filter((v) => !search || v.name.toLowerCase().includes(search.trim().toLowerCase()))

  const spawn = async (v, livery, extras) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui("nexdev_garages:nui:spawn-job-vehicle", { index: v.index, livery, extras }, { ok: true })
    setBusy(false)
    if (!resp.ok && resp.notice) flash(resp.notice)
  }

  const openSetup = async (v) => {
    const resp = await fetchNui("nexdev_garages:nui:get-vehicle-setup", { index: v.index }, { liveries: 3, extras: [1, 2, 5] })
    setSetupFor({ vehicle: v, liveries: resp.liveries || 0, extras: resp.extras || [] })
  }

  return (
    <Panel
      icon={<Icon name="garage" className="w-[18px] h-[18px]" />}
      title={garageLabel || garageId}
      onClose={onClose}
      footerLeft={`${filtered.length} ${t("vehicles")}`}
    >
      <div className="shrink-0 flex items-center gap-2.5 px-5 py-3.5 bg-ox-surface border-b border-ox-border">
        <div className="relative flex-1 min-w-0">
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={t("search")}
            className="ox-input-slim !pl-9"
          />
          <Icon
            name="search"
            className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none text-ox-dim"
          />
        </div>
      </div>

      <div className="ox-body ox-stack flex-1 min-h-0 overflow-y-auto px-4 py-3.5 gap-2.5">
        {filtered.map((v, i) => (
          <div
            key={v.index}
            style={{ animationDelay: `${Math.min(i, 12) * 22}ms` }}
            className={`animate-rise grid grid-cols-[auto_minmax(0,1fr)_auto] items-stretch overflow-hidden ${
              v.locked ? "ox-card-static opacity-55" : "ox-card"
            }`}
          >
            <div className="flex items-center pl-4 py-3">
              <div className="w-[86px] h-[50px] rounded-[7px] border border-ox-border-light thumb-stripes flex items-center justify-center flex-shrink-0 text-[19px] font-bold text-ox-dim overflow-hidden">
                {v.image ? (
                  <img
                    src={v.image}
                    alt=""
                    className="w-full h-full object-contain"
                    onError={(e) => (e.target.style.display = "none")}
                  />
                ) : (
                  initials(v.name)
                )}
              </div>
            </div>

            <div className="flex flex-col gap-[7px] min-w-0 px-3.5 py-3 justify-center">
              <div className="text-[14.5px] font-bold text-ox-bright truncate leading-[1.2]">{v.name}</div>
              <div className="flex items-center gap-1.5 flex-wrap">
                {v.plate && <span className="ox-plate">{v.plate}</span>}
                {v.locked && (
                  <span className="inline-flex items-center h-[22px] px-[7px] text-[11px] font-medium text-ox-muted border border-ox-border rounded-[6px] whitespace-nowrap">
                    Rank {v.minJobGrade}+
                  </span>
                )}
              </div>
            </div>

            <div className="flex items-center gap-2 flex-shrink-0 pr-4 py-3">
              {!v.locked && (
                <PrimaryButton small onClick={() => (v.hasSetupMenu ? openSetup(v) : spawn(v))}>
                  {t("vehicleTakeOut")}
                </PrimaryButton>
              )}
            </div>
          </div>
        ))}

        {filtered.length === 0 && (
          <EmptyState
            icon={search.trim() ? "search" : "car"}
            title={search.trim() ? t("noSearchResults") : t("noVehiclesAvailableToDrive")}
            description={search.trim() ? t("noSearchResultsHint") : undefined}
          />
        )}
      </div>

      <SetupModal
        setup={setupFor}
        t={t}
        onClose={() => setSetupFor(null)}
        onConfirm={(livery, extras) => {
          spawn(setupFor.vehicle, livery, extras)
          setSetupFor(null)
        }}
      />
    </Panel>
  )
}

function SetupModal({ setup, t, onClose, onConfirm }) {
  const [livery, setLivery] = useState("")
  const [extras, setExtras] = useState({})

  React.useEffect(() => {
    if (setup) {
      setLivery(setup.vehicle.livery != null ? String(setup.vehicle.livery) : "")
      const initial = {}
      for (const id of setup.extras) initial[id] = (setup.vehicle.extras || []).includes(id)
      setExtras(initial)
    }
  }, [setup])

  if (!setup) return null

  const liveryOptions = Array.from({ length: setup.liveries }, (_, i) => i)

  return (
    <Modal
      open={!!setup}
      onClose={onClose}
      icon="settings"
      title={t("vehicleSetup")}
      subtitle={setup.vehicle?.name}
      footer={
        <>
          <PrimaryButton
            onClick={() =>
              onConfirm(
                livery === "" ? null : Number(livery),
                Object.entries(extras).filter(([, on]) => on).map(([id]) => Number(id))
              )
            }
          >
            {t("vehicleTakeOut")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      <div className="flex flex-col gap-[7px]">
        <span className="ox-label">{t("liveries")}</span>
        {liveryOptions.length ? (
          <Select value={livery} onChange={setLivery}>
            <option value="">{t("none")}</option>
            {liveryOptions.map((i) => (
              <option key={i} value={i}>
                {t("livery")} {i + 1}
              </option>
            ))}
          </Select>
        ) : (
          <div className="ox-note justify-center">{t("noLiveries")}</div>
        )}
      </div>

      <div className="flex flex-col gap-[10px]">
        <span className="ox-label">{t("extras")}</span>
        {setup.extras.length ? (
          <div className="ox-card-static grid grid-cols-2 gap-x-3 gap-y-2.5 px-3.5 py-3">
            {setup.extras.map((id) => (
              <Checkbox
                key={id}
                checked={!!extras[id]}
                onToggle={() => setExtras((e) => ({ ...e, [id]: !e[id] }))}
                label={`${t("extra")} ${id}`}
              />
            ))}
          </div>
        ) : (
          <div className="ox-note justify-center">{t("noExtras")}</div>
        )}
      </div>
    </Modal>
  )
}
