import React, { useMemo, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeT } from "../lib/format"
import { Panel, PrimaryButton, OutlineButton, Modal, Field, TextInput, Select, CloseButton, EmptyState } from "./ui"
import { Icon } from "./icons"

const GARAGE_TYPES = [
  { value: "personal", labelKey: "garage" },
  { value: "job", labelKey: "jobGarage" },
  { value: "gang", labelKey: "gangGarage" },
  { value: "impound", labelKey: "impound" },
]

const SOURCE_LABELS = {
  config: "garageSourceConfig",
  override: "garageSourceOverride",
  custom: "garageSourceCustom",
  hidden: "garageSourceHidden",
}

/** /garagesadmin UI: config + custom garages. */
export default function CustomGaragesScreen({ data, onClose, flash }) {
  const t = makeT(data.locale)
  const [garages, setGarages] = useState(data.garages || [])
  const [search, setSearch] = useState("")
  const [editing, setEditing] = useState(null)
  const [confirmDelete, setConfirmDelete] = useState(null)

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase()
    return q ? garages.filter((g) => g.name.toLowerCase().includes(q)) : garages
  }, [garages, search])

  const onSaved = (resp, isNew) => {
    if (resp.ok) {
      if (resp.garages) setGarages(resp.garages)
      setEditing(null)
      flash(isNew ? t("garageCreatedSuccess") : t("garageUpdatedSuccess"))
    } else if (resp.notice) {
      flash(resp.notice)
    }
  }

  const doDelete = async (g) => {
    let payload
    if (g.source === "config" && !g.id) {
      payload = { hideConfig: true, name: g.name }
    } else if (g.source === "hidden" || g.hidden) {
      payload = { id: g.id, restore: true }
    } else {
      payload = { id: g.id }
    }

    const resp = await fetchNui("nex:customGarage:delete", payload, { ok: true, garages: garages.filter((x) => x.name !== g.name) })
    setConfirmDelete(null)
    if (resp.ok && resp.garages) setGarages(resp.garages)
    if (resp.ok && g.source === "hidden") flash(t("garageRestoredSuccess"))
  }

  const garageTypeLabel = (type) => {
    const match = GARAGE_TYPES.find((x) => x.value === type)
    return match ? t(match.labelKey) : type
  }

  const deletePrompt = (g) => {
    if (g.source === "config" && !g.id) return t("hideConfigGarageConfirm")
    if (g.source === "hidden" || g.hidden) return t("restoreGarageConfirm")
    return t("garageDeleteConfirm")
  }

  const deleteActionLabel = (g) => {
    if (g.source === "hidden" || g.hidden) return t("restore")
    return t("delete")
  }

  const teleportTo = async (g) => {
    if (!g.coords) {
      flash(t("teleportToGarageFailed"))
      return
    }

    const resp = await fetchNui("nex:customGarage:teleport", { coords: g.coords, name: g.name }, { ok: true })
    if (!resp.ok) {
      flash(t("teleportToGarageFailed"))
    }
  }

  const exportGarages = async () => {
    const resp = await fetchNui("nex:customGarage:export", {}, { ok: true, garages: [] })
    if (!resp.ok || !resp.garages) return

    const blob = new Blob([JSON.stringify({ garages: resp.garages }, null, 2)], { type: "application/json" })
    const url = URL.createObjectURL(blob)
    const link = document.createElement("a")
    link.href = url
    link.download = "nex-garages-export.json"
    link.click()
    URL.revokeObjectURL(url)
    flash(t("customGarageExportSuccess"))
  }

  const importGarages = () => {
    const input = document.createElement("input")
    input.type = "file"
    input.accept = "application/json,.json"
    input.onchange = async () => {
      const file = input.files?.[0]
      if (!file) return
      try {
        const payload = JSON.parse(await file.text())
        const resp = await fetchNui("nex:customGarage:import", payload, { ok: true, garages: [] })
        if (resp.ok) {
          if (resp.garages) setGarages(resp.garages)
          if (resp.notice) flash(resp.notice)
        } else if (resp.notice) {
          flash(resp.notice)
        }
      } catch {
        flash(t("customGarageImportInvalid"))
      }
    }
    input.click()
  }

  return (
    <Panel icon={<Icon name="settings" className="w-[18px] h-[18px]" />} title={t("manageGarages")} onClose={onClose} footerLeft={`${filtered.length}`}>
      <div className="flex items-center gap-[10px] px-5 py-[14px] border-b border-white/[0.06] flex-shrink-0">
        <div className="flex items-center gap-[10px] flex-1 bg-white/5 border border-white/10 rounded-[10px] px-[14px] h-[42px] focus-within:border-white/30 transition-colors">
          <Icon name="search" className="w-4 h-4 text-white/40 flex-shrink-0" />
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={t("privGarageSearch")}
            className="bg-transparent border-none text-white font-sans text-[13.5px] font-medium w-full"
          />
        </div>
        <div
          onClick={() => setEditing("new")}
          className="h-[42px] px-[18px] flex items-center gap-2 bg-white text-black rounded-[10px] text-[13px] font-semibold cursor-pointer whitespace-nowrap flex-shrink-0 hover:bg-white/[0.82] transition-colors"
        >
          <Icon name="plus" className="w-4 h-4" />
          <span>{t("createGarage")}</span>
        </div>
        <OutlineButton onClick={exportGarages}>{t("exportGarages")}</OutlineButton>
        <OutlineButton onClick={importGarages}>{t("importGarages")}</OutlineButton>
      </div>

      <div className="flex-1 overflow-y-auto min-h-0 flex flex-col">
        {filtered.map((g) => (
          <div key={g.id || `config-${g.name}`} className="flex items-center gap-[14px] px-5 py-[14px] border-b border-white/5 flex-shrink-0">
            <div className="flex flex-col gap-[6px] flex-1 min-w-0">
              <div className="flex items-center gap-2 flex-wrap">
                <div className="text-[14.5px] font-semibold">{g.name}</div>
                {g.source && SOURCE_LABELS[g.source] && (
                  <span className="text-[10px] uppercase tracking-wide px-2 py-0.5 rounded-md bg-white/10 text-white/55 font-semibold">
                    {t(SOURCE_LABELS[g.source])}
                  </span>
                )}
              </div>
              <div className="flex items-center gap-[10px] text-[12px] text-white/45 font-medium flex-wrap">
                <span>{garageTypeLabel(g.garageType)}</span>
                <span>·</span>
                <span>{t(g.type || "car")}</span>
                <span>·</span>
                <span className="font-mono text-[11px]">
                  {g.coords ? `${g.coords.x.toFixed(1)}, ${g.coords.y.toFixed(1)}, ${g.coords.z.toFixed(1)}` : "—"}
                </span>
                {g.vehicleClasses?.length > 0 && (
                  <>
                    <span>·</span>
                    <span>{g.vehicleClasses.join(", ")}</span>
                  </>
                )}
              </div>
            </div>
            <OutlineButton onClick={() => teleportTo(g)} className={!g.coords ? "opacity-40 pointer-events-none" : ""}>
              <span className="flex items-center gap-1.5">
                <Icon name="map-pin" className="w-3.5 h-3.5" />
                {t("teleportToGarage")}
              </span>
            </OutlineButton>
            <OutlineButton onClick={() => setEditing(g)}>{t("edit")}</OutlineButton>
            <OutlineButton muted onClick={() => setConfirmDelete(g)}>
              {deleteActionLabel(g)}
            </OutlineButton>
          </div>
        ))}

        {filtered.length === 0 && (
          <EmptyState icon="settings" title={t("noCustomGarages")} description={t("createGarage")} />
        )}
      </div>

      <EditModal
        garage={editing}
        t={t}
        jobs={data.jobs || []}
        gangs={data.gangs || []}
        vehicleClassConfig={data.vehicleClasses || { enabled: false, tiers: [] }}
        onClose={() => setEditing(null)}
        onSaved={onSaved}
      />

      <Modal
        open={!!confirmDelete}
        onClose={() => setConfirmDelete(null)}
        title={confirmDelete ? deleteActionLabel(confirmDelete) : t("delete")}
        footer={
          <>
            <PrimaryButton onClick={() => confirmDelete && doDelete(confirmDelete)}>{t("yes")}</PrimaryButton>
            <OutlineButton muted onClick={() => setConfirmDelete(null)}>
              {t("no")}
            </OutlineButton>
          </>
        }
      >
        <div className="text-[13px] text-white/70">{confirmDelete ? deletePrompt(confirmDelete) : ""}</div>
      </Modal>
    </Panel>
  )
}

function EditModal({ garage, t, jobs, gangs, vehicleClassConfig, onClose, onSaved }) {
  const isNew = garage === "new"
  const open = garage != null && garage !== false
  const g = open && !isNew ? garage : null
  const isConfigEdit = !!g && g.source === "config" && !g.id
  const nameLocked = !!g && g.source !== "custom"

  const [name, setName] = useState("")
  const [garageType, setGarageType] = useState("personal")
  const [type, setType] = useState("car")
  const [distance, setDistance] = useState("15")
  const [coords, setCoords] = useState(null)
  const [spawn, setSpawn] = useState(null)
  const [restrictions, setRestrictions] = useState([])
  const [pickRestriction, setPickRestriction] = useState("")
  const [showBlip, setShowBlip] = useState(true)
  const [vehicleClasses, setVehicleClasses] = useState([])

  const classTiers = vehicleClassConfig?.enabled ? vehicleClassConfig.tiers || [] : []

  const toggleVehicleClass = (classId) => {
    setVehicleClasses((current) =>
      current.includes(classId) ? current.filter((id) => id !== classId) : [...current, classId]
    )
  }

  React.useEffect(() => {
    if (!open) return
    if (isNew) {
      setName("")
      setGarageType("personal")
      setType("car")
      setDistance("15")
      setCoords(null)
      setSpawn(null)
      setRestrictions([])
      setVehicleClasses([])
      setShowBlip(true)
    } else if (g) {
      setName(g.name || "")
      setGarageType(g.garageType || "personal")
      setType(g.type || "car")
      setDistance(String(g.distance || 15))
      setCoords(g.coords || null)
      setSpawn(g.spawn || null)
      setRestrictions(g.restrictions || [])
      setVehicleClasses(g.vehicleClasses || [])
      setShowBlip(g.showBlip !== false)
    }
    setPickRestriction("")
  }, [open, garage, isNew, g])

  const restrictionOptions = garageType === "gang" ? gangs : garageType === "job" || garageType === "impound" ? jobs : []

  const getCoords = async (kind) => {
    if (kind === "spawn") {
      const c = await fetchNui(
        "nex:customGarage:getCoords",
        { kind: "spawn", vehicleType: type, existingSpawn: spawn },
        null
      )
      if (c) setSpawn(c)
      return
    }

    const c = await fetchNui("nex:customGarage:getCoords", { kind: "interaction" }, { x: 215.1, y: -805.2, z: 30.8 })
    setCoords({ x: c.x, y: c.y, z: c.z })
  }

  const addRestriction = () => {
    const entry = restrictionOptions.find((x) => x.name === pickRestriction)
    if (!entry || restrictions.includes(entry.name)) return
    setRestrictions([...restrictions, entry.name])
    setPickRestriction("")
  }

  const save = async () => {
    if (!name.trim()) return
    const body = {
      name: name.trim(),
      garageType,
      type,
      distance: Math.max(5, Number(distance) || 15),
      coords: coords || "current",
      spawn: spawn || "current",
      restrictions: restrictions.map((name) => ({ name })),
      vehicleClasses,
      showBlip,
    }

    if (g?.id) body.id = g.id
    if (isConfigEdit || g?.source === "config") body.configName = g.name

    const cb = isNew || isConfigEdit ? "nex:customGarage:create" : "nex:customGarage:update"
    const resp = await fetchNui(cb, body, { ok: true })
    onSaved(resp, isNew || isConfigEdit)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title={isNew ? t("createGarage") : t("editGarage")}
      width={460}
      footer={
        <>
          <PrimaryButton onClick={save} className={!name.trim() ? "opacity-40 pointer-events-none" : ""}>
            {t("save")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("no")}
          </OutlineButton>
        </>
      }
    >
      {isNew && (
        <div className="px-4 py-3 bg-white/[0.03] border border-white/[0.07] rounded-[10px] text-[12px] text-white/50 leading-relaxed">
          <span className="text-white/75 font-semibold">{t("pgAlertHeadsUp")} </span>
          {t("cgAlertText")}
        </div>
      )}

      {isConfigEdit && (
        <div className="px-4 py-3 bg-white/[0.03] border border-white/[0.07] rounded-[10px] text-[12px] text-white/50 leading-relaxed">
          {t("configGarageEditHint")}
        </div>
      )}

      <Field label={t("garageName")}>
        <TextInput value={name} onChange={setName} placeholder="…" disabled={nameLocked} />
      </Field>

      <div className="grid grid-cols-2 gap-3">
        <Field label={t("garageCategory")}>
          <Select value={garageType} onChange={setGarageType}>
            {GARAGE_TYPES.map((g) => (
              <option key={g.value} value={g.value}>
                {t(g.labelKey)}
              </option>
            ))}
          </Select>
        </Field>
        <Field label={t("type")}>
          <Select value={type} onChange={setType}>
            <option value="car">{t("car")}</option>
            <option value="air">{t("air")}</option>
            <option value="sea">{t("sea")}</option>
          </Select>
        </Field>
      </div>

      <Field label="Distance">
        <TextInput value={distance} onChange={(v) => setDistance(v.replace(/[^0-9]/g, ""))} mono />
      </Field>

      {type === "car" && classTiers.length > 0 && (
        <Field label={t("vehicleClasses")}>
          <div className="flex flex-col gap-2">
            <div className="text-[12px] text-white/45 leading-relaxed">{t("vehicleClassesHint")}</div>
            <div className="flex flex-wrap gap-2">
              {classTiers.map((tier) => {
                const active = vehicleClasses.includes(tier.id)
                return (
                  <div
                    key={tier.id}
                    onClick={() => toggleVehicleClass(tier.id)}
                    className={`h-[34px] px-3 flex items-center rounded-[8px] border text-[12.5px] font-medium cursor-pointer transition-colors ${
                      active
                        ? "bg-white text-black border-white"
                        : "bg-white/[0.04] text-white/70 border-white/[0.12] hover:border-white/[0.28]"
                    }`}
                  >
                    {tier.label || tier.id}
                  </div>
                )
              })}
            </div>
            {vehicleClasses.length === 0 && (
              <div className="text-[12px] text-white/40">{t("allVehicleClasses")}</div>
            )}
          </div>
        </Field>
      )}

      <Field label={t("interactionLocation")}>
        <div className="flex items-center gap-2">
          <div className="flex-1 h-[42px] flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[9px] font-mono text-[12px] text-white/70">
            {coords ? `${coords.x.toFixed(1)}, ${coords.y.toFixed(1)}, ${coords.z.toFixed(1)}` : "—"}
          </div>
          <OutlineButton onClick={() => getCoords("interaction")}>{t("getCurrentCoords")}</OutlineButton>
        </div>
      </Field>

      <Field label={t("spawnLocation")}>
        <div className="flex items-center gap-2">
          <div className="flex-1 h-[42px] flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[9px] font-mono text-[12px] text-white/70">
            {spawn ? `${spawn.x.toFixed(1)}, ${spawn.y.toFixed(1)}, ${spawn.z.toFixed(1)} @ ${spawn.h.toFixed(0)}°` : "—"}
          </div>
          <OutlineButton onClick={() => getCoords("spawn")}>{t("placeSpawnVehicle")}</OutlineButton>
        </div>
      </Field>

      {(garageType === "job" || garageType === "gang" || garageType === "impound") && (
        <Field label={garageType === "gang" ? t("gangs") : t("jobs")}>
          <div className="flex flex-col gap-2">
            {restrictions.map((r) => (
              <div
                key={r}
                className="flex items-center justify-between px-3 py-2 bg-white/[0.04] border border-white/[0.08] rounded-lg"
              >
                <span className="text-[12.5px] font-medium">{r}</span>
                <CloseButton small onClick={() => setRestrictions(restrictions.filter((x) => x !== r))} />
              </div>
            ))}
            {restrictions.length === 0 && <div className="text-[12px] text-white/40">{t("noRestrictions")}</div>}
            <div className="flex items-center gap-2">
              <div className="flex-1">
                <Select value={pickRestriction} onChange={setPickRestriction}>
                  <option value="">—</option>
                  {restrictionOptions.map((p) => (
                    <option key={p.name} value={p.name}>
                      {p.label || p.name}
                    </option>
                  ))}
                </Select>
              </div>
              <OutlineButton onClick={addRestriction}>{t("add")}</OutlineButton>
            </div>
          </div>
        </Field>
      )}

      <label className="flex items-center gap-2 text-[13px] text-white/70 cursor-pointer">
        <input type="checkbox" checked={showBlip} onChange={(e) => setShowBlip(e.target.checked)} className="accent-white" />
        {t("showBlip")}
      </label>
    </Modal>
  )
}
