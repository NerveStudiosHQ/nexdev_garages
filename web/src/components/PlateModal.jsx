import React, { useEffect, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeT } from "../lib/format"
import { Modal, PrimaryButton, OutlineButton, Field, TextInput } from "./ui"

/** /vplate admin flow: change a vehicle's plate. */
export default function PlateModal({ open, data, onClose, flash }) {
  const t = makeT(data?.locale)
  const [newPlate, setNewPlate] = useState("")
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    if (open) setNewPlate("")
  }, [open])

  if (!data) return null

  const confirm = async () => {
    const plate = newPlate.trim().toUpperCase()
    if (!plate || plate.length > 8 || busy) return
    setBusy(true)
    const resp = await fetchNui("nex:plateConfirm", { plate: data.plate, newPlate: plate }, { ok: true })
    setBusy(false)
    if (resp.ok) onClose()
    else if (resp.notice) flash(resp.notice)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title={t("changeVehiclePlate")}
      footer={
        <>
          <PrimaryButton onClick={confirm} className={!newPlate.trim() || busy ? "opacity-40 pointer-events-none" : ""}>
            {t("save")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      <Field label={t("vehiclePlate")}>
        <div className="h-10 flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[10px] font-mono text-[13px] font-semibold text-white/85">
          {data.plate}
        </div>
      </Field>
      <Field label={t("newPlate")}>
        <TextInput
          value={newPlate}
          onChange={(v) => setNewPlate(v.toUpperCase().slice(0, 8))}
          mono
          placeholder="ABC123"
          onKeyDown={(e) => e.key === "Enter" && confirm()}
        />
      </Field>
    </Modal>
  )
}
