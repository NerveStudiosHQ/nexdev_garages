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
    const resp = await fetchNui("nex:spawnJobVehicle", { index: v.index, livery, extras }, { ok: true })
    setBusy(false)
    if (!resp.ok && resp.notice) flash(resp.notice)
  }

  const openSetup = async (v) => {
    const resp = await fetchNui("nex:getVehicleSetup", { index: v.index }, { liveries: 3, extras: [1, 2, 5] })
    setSetupFor({ vehicle: v, liveries: resp.liveries || 0, extras: resp.extras || [] })
  }

  return (
    <Panel
      icon={<Icon name="garage" className="w-[18px] h-[18px]" />}
      title={garageLabel || garageId}
      onClose={onClose}
      footerLeft={`${filtered.length} ${t("vehicles")}`}
    >
      <div className="flex items-center gap-[10px] px-5 py-[14px] border-b border-white/[0.06] flex-shrink-0">
        <div className="flex items-center gap-[10px] flex-1 bg-white/5 border border-white/10 rounded-[10px] px-[14px] h-10 focus-within:border-white/30 transition-colors">
          <Icon name="search" className="w-4 h-4 text-white/40 flex-shrink-0" />
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={t("search")}
            className="bg-transparent border-none text-white font-sans text-[13.5px] font-medium w-full"
          />
        </div>
      </div>

      <div className="flex-1 overflow-y-auto min-h-0 flex flex-col">
        {filtered.map((v) => (
          <div
            key={v.index}
            className={`flex items-center gap-[14px] px-5 py-[14px] border-b border-white/5 flex-shrink-0 ${
              v.locked ? "opacity-40" : ""
            }`}
          >
            <div className="w-[86px] h-[50px] rounded-lg border border-white/[0.08] thumb-stripes flex items-center justify-center flex-shrink-0 text-[20px] font-bold text-white/[0.22] overflow-hidden">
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
            <div className="flex flex-col gap-[7px] flex-1 min-w-0">
              <div className="text-[14.5px] font-semibold whitespace-nowrap overflow-hidden text-ellipsis">{v.name}</div>
              <div className="flex items-center gap-2">
                {v.plate && (
                  <span className="inline-flex items-center h-[21px] px-[7px] font-mono text-[11px] font-semibold text-black bg-white rounded-[6px] whitespace-nowrap">
                    {v.plate}
                  </span>
                )}
                {v.locked && (
                  <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-medium text-white/45 border border-white/[0.14] rounded-[6px] whitespace-nowrap">
                    Rank {v.minJobGrade}+
                  </span>
                )}
              </div>
            </div>
            {!v.locked && (
              <div className="flex items-center gap-2 flex-shrink-0">
                <PrimaryButton small onClick={() => (v.hasSetupMenu ? openSetup(v) : spawn(v))}>
                  {t("vehicleTakeOut")}
                </PrimaryButton>
              </div>
            )}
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
      title={t("vehicleSetup")}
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
        <span className="text-[12.5px] font-medium text-white/65">{t("liveries")}</span>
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
          <div className="text-[12.5px] text-white/45">{t("noLiveries")}</div>
        )}
      </div>

      <div className="flex flex-col gap-[10px]">
        <span className="text-[12.5px] font-medium text-white/65">{t("extras")}</span>
        {setup.extras.length ? (
          <div className="grid grid-cols-2 gap-2">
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
          <div className="text-[12.5px] text-white/45">{t("noExtras")}</div>
        )}
      </div>
    </Modal>
  )
}
