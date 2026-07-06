import React, { useMemo, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeT } from "../lib/format"
import { Panel, PrimaryButton, OutlineButton, Modal, Field, TextInput, Select, CloseButton } from "./ui"

/** /privategarages admin UI: list, create, edit, delete private garages. */
export default function PrivateGaragesScreen({ data, onClose, flash, toast }) {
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
    const resp = await fetchNui("nex:privGarage:delete", { id: g.id }, { ok: true, garages: garages.filter((x) => x.id !== g.id) })
    setConfirmDelete(null)
    if (resp.ok && resp.garages) setGarages(resp.garages)
  }

  return (
    <Panel icon="⌂" title={t("createPrivateGarage")} onClose={onClose} footerLeft={`${filtered.length}`} toast={toast}>
      <div className="flex items-center gap-[10px] px-5 py-[14px] border-b border-white/[0.06] flex-shrink-0">
        <div className="flex items-center gap-[10px] flex-1 bg-white/5 border border-white/10 rounded-[10px] px-[14px] h-[42px] focus-within:border-white/30 transition-colors">
          <span className="text-[14px] text-white/40">⌕</span>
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
          <span className="text-[14px]">+</span>
          <span>{t("createPrivateGarage")}</span>
        </div>
      </div>

      <div className="flex-1 overflow-y-auto min-h-0 flex flex-col">
        {filtered.map((g) => (
          <div key={g.id} className="flex items-center gap-[14px] px-5 py-[14px] border-b border-white/5 flex-shrink-0">
            <div className="flex flex-col gap-[6px] flex-1 min-w-0">
              <div className="text-[14.5px] font-semibold">{g.name}</div>
              <div className="flex items-center gap-[10px] text-[12px] text-white/45 font-medium">
                <span className="font-mono text-[11px]">
                  {g.coords ? `${g.coords.x.toFixed(1)}, ${g.coords.y.toFixed(1)}, ${g.coords.z.toFixed(1)}` : "—"}
                </span>
                <span>·</span>
                <span>
                  {t("owners")}: {(g.owners || []).length}
                </span>
                <span>·</span>
                <span>{t(g.type || "car")}</span>
              </div>
            </div>
            <OutlineButton onClick={() => setEditing(g)}>{t("edit")}</OutlineButton>
            <OutlineButton muted onClick={() => setConfirmDelete(g)}>
              {t("delete")}
            </OutlineButton>
          </div>
        ))}

        {filtered.length === 0 && (
          <div className="flex flex-col items-center gap-[10px] py-[90px] text-white/35">
            <div className="text-[24px]">⌂</div>
            <div className="text-[13px] font-semibold">{t("noPrivateGarages")}</div>
          </div>
        )}
      </div>

      <EditModal garage={editing} t={t} players={data.players || []} onClose={() => setEditing(null)} onSaved={onSaved} />

      <Modal
        open={!!confirmDelete}
        onClose={() => setConfirmDelete(null)}
        title={t("delete")}
        footer={
          <>
            <PrimaryButton onClick={() => doDelete(confirmDelete)}>{t("yes")}</PrimaryButton>
            <OutlineButton muted onClick={() => setConfirmDelete(null)}>
              {t("no")}
            </OutlineButton>
          </>
        }
      >
        <div className="text-[13px] text-white/70">{t("garageDeleteConfirm")}</div>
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
    const c = await fetchNui("nex:privGarage:getCoords", {}, { x: 215.1, y: -805.2, z: 30.8, h: 90.0 })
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
    const cb = isNew ? "nex:privGarage:create" : "nex:privGarage:update"
    if (!isNew) body.id = garage.id
    const resp = await fetchNui(cb, body, { ok: true })
    onSaved(resp, isNew)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title={isNew ? t("createPrivateGarage") : t("editPrivateGarage")}
      width={440}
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
          {t("pgAlertText")}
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
          <div className="flex-1 h-[42px] flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[9px] font-mono text-[12px] text-white/70">
            {coords ? `${coords.x.toFixed(1)}, ${coords.y.toFixed(1)}, ${coords.z.toFixed(1)} @ ${coords.h.toFixed(0)}°` : "—"}
          </div>
          <OutlineButton onClick={getCoords}>{t("getCurrentCoords")}</OutlineButton>
        </div>
      </Field>

      <Field label={t("owners")}>
        <div className="flex flex-col gap-2">
          {owners.map((o) => (
            <div
              key={o.identifier}
              className="flex items-center justify-between px-3 py-2 bg-white/[0.04] border border-white/[0.08] rounded-lg"
            >
              <div className="flex items-center gap-2 min-w-0">
                <span className="text-[12.5px] font-medium whitespace-nowrap overflow-hidden text-ellipsis">
                  {o.name || o.identifier}
                </span>
                <span className="font-mono text-[10.5px] text-white/40">{o.identifier}</span>
              </div>
              <CloseButton small onClick={() => setOwners(owners.filter((x) => x.identifier !== o.identifier))} />
            </div>
          ))}
          {owners.length === 0 && <div className="text-[12px] text-white/40">{t("noPlayers")}</div>}
          <div className="flex items-center gap-2">
            <div className="flex-1">
              <Select value={pickPlayer} onChange={setPickPlayer}>
                <option value="">—</option>
                {players.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name} ({p.identifier})
                  </option>
                ))}
              </Select>
            </div>
            <OutlineButton onClick={addOwner}>{t("addPlayer")}</OutlineButton>
          </div>
        </div>
      </Field>
    </Modal>
  )
}
