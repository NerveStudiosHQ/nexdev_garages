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
  CloseButton,
  EmptyState,
  Readout,
} from "./ui"
import { Icon } from "./icons"

/** /privategarages admin UI: list, create, edit, delete private garages. */
export default function PrivateGaragesScreen({ data, onClose, flash }) {
  const t = makeT(data.locale)
  const [garages, setGarages] = useState(data.garages || [])
  const [search, setSearch] = useState("")
  const [editing, setEditing] = useState(null) // false=closed, "new", or garage object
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
    const resp = await fetchNui("nexdev_garages:nui:priv-garage-delete", { id: g.id }, { ok: true, garages: garages.filter((x) => x.id !== g.id) })
    setConfirmDelete(null)
    if (resp.ok && resp.garages) setGarages(resp.garages)
  }

  return (
    <Panel icon={<Icon name="home" className="w-[18px] h-[18px]" />} title={t("createPrivateGarage")} onClose={onClose} footerLeft={`${filtered.length} ${t("garages")}`}>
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
          <span>{t("createPrivateGarage")}</span>
        </PrimaryButton>
      </div>

      <div className="ox-body ox-stack flex-1 min-h-0 overflow-y-auto px-4 py-3.5 gap-2.5">
        {filtered.map((g, i) => (
          <div
            key={g.id}
            style={{ animationDelay: `${Math.min(i, 12) * 22}ms` }}
            className="ox-card animate-rise flex items-center gap-3 px-4 py-3"
          >
            <div className="flex flex-col gap-[6px] flex-1 min-w-0">
              <div className="text-[14.5px] font-bold text-ox-bright truncate leading-[1.2]">{g.name}</div>
              <div className="flex items-center gap-2 text-[12px] text-ox-muted font-medium flex-wrap">
                <span className="font-mono text-[11px] tabular-nums">
                  {g.coords ? `${g.coords.x.toFixed(1)}, ${g.coords.y.toFixed(1)}, ${g.coords.z.toFixed(1)}` : "—"}
                </span>
                <span className="text-ox-dim">·</span>
                <span>
                  {t("owners")}: {(g.owners || []).length}
                </span>
                <span className="text-ox-dim">·</span>
                <span>{t(g.type || "car")}</span>
              </div>
            </div>
            <ActionGroup className="h-9 flex-shrink-0">
              <GroupButton onClick={() => setEditing(g)}>{t("edit")}</GroupButton>
              <GroupButton onClick={() => setConfirmDelete(g)}>{t("delete")}</GroupButton>
            </ActionGroup>
          </div>
        ))}

        {filtered.length === 0 && (
          <EmptyState icon="home" title={t("noPrivateGarages")} />
        )}
      </div>

      <EditModal garage={editing} t={t} players={data.players || []} onClose={() => setEditing(null)} onSaved={onSaved} />

      <Modal
        open={!!confirmDelete}
        onClose={() => setConfirmDelete(null)}
        icon="warning"
        title={t("delete")}
        subtitle={confirmDelete?.name}
        footer={
          <>
            <DangerButton onClick={() => doDelete(confirmDelete)}>{t("yes")}</DangerButton>
            <OutlineButton muted onClick={() => setConfirmDelete(null)}>
              {t("cancel")}
            </OutlineButton>
          </>
        }
      >
        <div className="ox-note-danger">{t("garageDeleteConfirm")}</div>
      </Modal>
    </Panel>
  )
}

function EditModal({ garage, t, players, onClose, onSaved }) {
  const isNew = garage === "new"
  const open = !!garage

  const [name, setName] = useState("")
  const [type, setType] = useState("car")
  const [distance, setDistance] = useState("10")
  const [coords, setCoords] = useState(null)
  const [owners, setOwners] = useState([])
  const [pickPlayer, setPickPlayer] = useState("")

  React.useEffect(() => {
    if (!open) return
    if (isNew) {
      setName("")
      setType("car")
      setDistance("10")
      setCoords(null)
      setOwners([])
    } else {
      setName(garage.name || "")
      setType(garage.type || "car")
      setDistance(String(garage.distance || 10))
      setCoords(garage.coords || null)
      setOwners(garage.owners || [])
    }
    setPickPlayer("")
  }, [open, garage])

  const getCoords = async () => {
    const c = await fetchNui("nexdev_garages:nui:priv-garage-get-coords", {}, { x: 215.1, y: -805.2, z: 30.8, h: 90.0 })
    setCoords(c)
  }

  const addOwner = () => {
    const p = players.find((x) => String(x.id) === pickPlayer)
    if (!p || owners.some((o) => o.identifier === p.identifier)) return
    setOwners([...owners, { identifier: p.identifier, name: p.name }])
    setPickPlayer("")
  }

  const save = async () => {
    if (!name.trim()) return
    const body = {
      name: name.trim(),
      type,
      distance: Math.max(5, Number(distance) || 10),
      coords: coords || "current",
      owners,
    }
    const cb = isNew ? "nexdev_garages:nui:priv-garage-create" : "nexdev_garages:nui:priv-garage-update"
    if (!isNew) body.id = garage.id
    const resp = await fetchNui(cb, body, { ok: true })
    onSaved(resp, isNew)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      icon="home"
      title={isNew ? t("createPrivateGarage") : t("editPrivateGarage")}
      width={440}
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
            {t("pgAlertText")}
          </span>
        </div>
      )}

      <Field label={t("garageName")}>
        <TextInput value={name} onChange={setName} placeholder="…" />
      </Field>

      <div className="grid grid-cols-2 gap-3">
        <Field label={t("type")}>
          <Select value={type} onChange={setType}>
            <option value="car">{t("car")}</option>
            <option value="air">{t("air")}</option>
            <option value="sea">{t("sea")}</option>
          </Select>
        </Field>
        <Field label="Distance">
          <TextInput value={distance} onChange={(v) => setDistance(v.replace(/[^0-9]/g, ""))} mono />
        </Field>
      </div>

      <Field label={t("location")}>
        <div className="flex items-center gap-2">
          <Readout mono className="flex-1 min-w-0 !text-[12px] truncate">
            {coords ? `${coords.x.toFixed(1)}, ${coords.y.toFixed(1)}, ${coords.z.toFixed(1)} @ ${coords.h.toFixed(0)}°` : "—"}
          </Readout>
          <OutlineButton size="toolbar" onClick={getCoords} className="flex-shrink-0">
            <Icon name="map-pin" className="w-3.5 h-3.5" />
            {t("getCurrentCoords")}
          </OutlineButton>
        </div>
      </Field>

      <Field label={t("owners")}>
        <div className="flex flex-col gap-2">
          {owners.map((o) => (
            <div key={o.identifier} className="ox-card-static flex items-center justify-between gap-2 pl-3.5 pr-2 py-2">
              <div className="flex items-center gap-2 min-w-0">
                <span className="text-[12.5px] font-semibold text-ox-subtle truncate">{o.name || o.identifier}</span>
                <span className="font-mono text-[10.5px] text-ox-dim truncate">{o.identifier}</span>
              </div>
              <CloseButton small onClick={() => setOwners(owners.filter((x) => x.identifier !== o.identifier))} />
            </div>
          ))}
          {owners.length === 0 && <div className="ox-note justify-center">{t("noPlayers")}</div>}
          <div className="flex items-center gap-2">
            <div className="flex-1 min-w-0">
              <Select value={pickPlayer} onChange={setPickPlayer}>
                <option value="">{t("selectPlaceholder")}</option>
                {players.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name} ({p.identifier})
                  </option>
                ))}
              </Select>
            </div>
            <OutlineButton size="toolbar" onClick={addOwner} className="flex-shrink-0">
              <Icon name="plus" className="w-3.5 h-3.5" />
              {t("addPlayer")}
            </OutlineButton>
          </div>
        </div>
      </Field>
    </Modal>
  )
}
