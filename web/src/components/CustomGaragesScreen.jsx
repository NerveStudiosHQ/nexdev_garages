import React, { useMemo, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeT } from "../lib/format"
import {
  Panel,
  PrimaryButton,
  OutlineButton,
  ActionGroup,
  GroupButton,
  DangerButton,
  Modal,
  Field,
  TextInput,
  Select,
  Checkbox,
  CloseButton,
  EmptyState,
  Readout,
} from "./ui"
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

    const resp = await fetchNui("nexdev_garages:nui:custom-garage-delete", payload, { ok: true, garages: garages.filter((x) => x.name !== g.name) })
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

    const resp = await fetchNui("nexdev_garages:nui:custom-garage-teleport", { coords: g.coords, name: g.name }, { ok: true })
    if (!resp.ok) {
      flash(t("teleportToGarageFailed"))
    }
  }

  const exportGarages = async () => {
    const resp = await fetchNui("nexdev_garages:nui:custom-garage-export", {}, { ok: true, garages: [] })
    if (!resp.ok) {
      if (resp.notice) flash(resp.notice)
      return
    }
    flash(resp.notice || t("customGarageExportSuccess"))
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
        const resp = await fetchNui("nexdev_garages:nui:custom-garage-import", payload, { ok: true, garages: [] })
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
    <Panel icon={<Icon name="settings" className="w-[18px] h-[18px]" />} title={t("manageGarages")} onClose={onClose} footerLeft={`${filtered.length} ${t("garages")}`}>
      <div className="shrink-0 flex items-center gap-2.5 px-5 py-3.5 bg-ox-surface border-b border-ox-border">
        <div className="relative flex-1 min-w-0">
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={t("privGarageSearch")}
            className="ox-input-slim !pl-9"
          />
          <Icon
            name="search"
            className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none text-ox-dim"
          />
        </div>
        <PrimaryButton size="toolbar" onClick={() => setEditing("new")} className="flex-shrink-0">
          <Icon name="plus" className="w-4 h-4" />
          <span>{t("createGarage")}</span>
        </PrimaryButton>
        <ActionGroup className="h-10 flex-shrink-0">
          <GroupButton onClick={exportGarages}>{t("exportGarages")}</GroupButton>
          <GroupButton onClick={importGarages}>{t("importGarages")}</GroupButton>
        </ActionGroup>
      </div>

      <div className="ox-body ox-stack flex-1 min-h-0 overflow-y-auto px-4 py-3.5 gap-2.5">
        {filtered.map((g, i) => (
          <div
            key={g.id || `config-${g.name}`}
            style={{ animationDelay: `${Math.min(i, 12) * 22}ms` }}
            className="ox-card animate-rise flex items-center gap-3 px-4 py-3"
          >
            <div className="flex flex-col gap-[6px] flex-1 min-w-0">
              <div className="flex items-center gap-2 flex-wrap">
                <div className="text-[14.5px] font-bold text-ox-bright leading-[1.2]">{g.name}</div>
                {g.source && SOURCE_LABELS[g.source] && (
                  <span className="inline-flex items-center h-[20px] px-[7px] text-[11px] rounded-[6px] bg-ox-elevated border border-ox-border-light text-ox-muted font-semibold">
                    {t(SOURCE_LABELS[g.source])}
                  </span>
                )}
              </div>
              <div className="flex items-center gap-2 text-[12px] text-ox-muted font-medium flex-wrap">
                <span>{garageTypeLabel(g.garageType)}</span>
                <span className="text-ox-dim">·</span>
                <span>{t(g.type || "car")}</span>
                <span className="text-ox-dim">·</span>
                <span className="font-mono text-[11px] tabular-nums">
                  {g.coords ? `${g.coords.x.toFixed(1)}, ${g.coords.y.toFixed(1)}, ${g.coords.z.toFixed(1)}` : "—"}
                </span>
                {g.vehicleClasses?.length > 0 && (
                  <>
                    <span className="text-ox-dim">·</span>
                    <span>{g.vehicleClasses.join(", ")}</span>
                  </>
                )}
              </div>
            </div>
            <ActionGroup className="h-9 flex-shrink-0">
              <GroupButton disabled={!g.coords} onClick={() => teleportTo(g)}>
                <Icon name="map-pin" className="w-3.5 h-3.5" />
                {t("teleportToGarage")}
              </GroupButton>
              <GroupButton onClick={() => setEditing(g)}>{t("edit")}</GroupButton>
              <GroupButton onClick={() => setConfirmDelete(g)}>{deleteActionLabel(g)}</GroupButton>
            </ActionGroup>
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
        icon="warning"
        title={confirmDelete ? deleteActionLabel(confirmDelete) : t("delete")}
        subtitle={confirmDelete?.name}
        footer={
          <>
            <DangerButton onClick={() => confirmDelete && doDelete(confirmDelete)}>{t("yes")}</DangerButton>
            <OutlineButton muted onClick={() => setConfirmDelete(null)}>
              {t("cancel")}
            </OutlineButton>
          </>
        }
      >
        <div className="ox-note-danger">{confirmDelete ? deletePrompt(confirmDelete) : ""}</div>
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
        "nexdev_garages:nui:custom-garage-get-coords",
        { kind: "spawn", vehicleType: type, existingSpawn: spawn },
        null
      )
      if (c) setSpawn(c)
      return
    }

    const c = await fetchNui("nexdev_garages:nui:custom-garage-get-coords", { kind: "interaction" }, { x: 215.1, y: -805.2, z: 30.8 })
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

    const cb = isNew || isConfigEdit ? "nexdev_garages:nui:custom-garage-create" : "nexdev_garages:nui:custom-garage-update"
    const resp = await fetchNui(cb, body, { ok: true })
    onSaved(resp, isNew || isConfigEdit)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      icon="settings"
      title={isNew ? t("createGarage") : t("editGarage")}
      subtitle={!isNew ? g?.name : undefined}
      width={460}
      footer={
        <>
          <PrimaryButton onClick={save} disabled={!name.trim()}>
            {t("save")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      {isNew && (
        <div className="ox-note">
          <Icon name="warning" className="w-4 h-4 flex-shrink-0 mt-px" />
          <span>
            <span className="font-bold text-ox-subtle">{t("pgAlertHeadsUp")} </span>
            {t("cgAlertText")}
          </span>
        </div>
      )}

      {isConfigEdit && <div className="ox-note">{t("configGarageEditHint")}</div>}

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
            <div className="ox-hint">{t("vehicleClassesHint")}</div>
            <div className="flex flex-wrap gap-1.5">
              {classTiers.map((tier) => (
                <button
                  key={tier.id}
                  type="button"
                  onClick={() => toggleVehicleClass(tier.id)}
                  className={`ox-toggle ox-toggle-sm ${vehicleClasses.includes(tier.id) ? "is-active" : ""}`}
                >
                  {tier.label || tier.id}
                </button>
              ))}
            </div>
            {vehicleClasses.length === 0 && <div className="ox-hint">{t("allVehicleClasses")}</div>}
          </div>
        </Field>
      )}

      <Field label={t("interactionLocation")}>
        <div className="flex items-center gap-2">
          <Readout mono className="flex-1 min-w-0 !text-[12px] truncate">
            {coords ? `${coords.x.toFixed(1)}, ${coords.y.toFixed(1)}, ${coords.z.toFixed(1)}` : "—"}
          </Readout>
          <OutlineButton size="toolbar" onClick={() => getCoords("interaction")} className="flex-shrink-0">
            <Icon name="map-pin" className="w-3.5 h-3.5" />
            {t("getCurrentCoords")}
          </OutlineButton>
        </div>
      </Field>

      <Field label={t("spawnLocation")}>
        <div className="flex items-center gap-2">
          <Readout mono className="flex-1 min-w-0 !text-[12px] truncate">
            {spawn ? `${spawn.x.toFixed(1)}, ${spawn.y.toFixed(1)}, ${spawn.z.toFixed(1)} @ ${spawn.h.toFixed(0)}°` : "—"}
          </Readout>
          <OutlineButton size="toolbar" onClick={() => getCoords("spawn")} className="flex-shrink-0">
            <Icon name="car" className="w-3.5 h-3.5" />
            {t("placeSpawnVehicle")}
          </OutlineButton>
        </div>
      </Field>

      {(garageType === "job" || garageType === "gang" || garageType === "impound") && (
        <Field label={garageType === "gang" ? t("gangs") : t("jobs")}>
          <div className="flex flex-col gap-2">
            {restrictions.map((r) => (
              <div key={r} className="ox-card-static flex items-center justify-between gap-2 pl-3.5 pr-2 py-2">
                <span className="text-[12.5px] font-semibold text-ox-subtle truncate">{r}</span>
                <CloseButton small onClick={() => setRestrictions(restrictions.filter((x) => x !== r))} />
              </div>
            ))}
            {restrictions.length === 0 && <div className="ox-note justify-center">{t("noRestrictions")}</div>}
            <div className="flex items-center gap-2">
              <div className="flex-1 min-w-0">
                <Select value={pickRestriction} onChange={setPickRestriction}>
                  <option value="">{t("selectPlaceholder")}</option>
                  {restrictionOptions.map((p) => (
                    <option key={p.name} value={p.name}>
                      {p.label || p.name}
                    </option>
                  ))}
                </Select>
              </div>
              <OutlineButton size="toolbar" onClick={addRestriction} className="flex-shrink-0">
                <Icon name="plus" className="w-3.5 h-3.5" />
                {t("add")}
              </OutlineButton>
            </div>
          </div>
        </Field>
      )}

      <div className="ox-card-static px-3.5 py-3">
        <Checkbox checked={showBlip} onToggle={() => setShowBlip(!showBlip)} label={t("showBlip")} />
      </div>
    </Modal>
  )
}
