import React, { useEffect, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeT } from "../lib/format"
import { Modal, PrimaryButton, OutlineButton, Field, TextInput, Readout } from "./ui"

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
    const resp = await fetchNui("nexdev_garages:nui:plate-confirm", { plate: data.plate, newPlate: plate }, { ok: true })
    setBusy(false)
    if (resp.ok) onClose()
    else if (resp.notice) flash(resp.notice)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      icon="pencil"
      title={t("changeVehiclePlate")}
      footer={
        <>
          <PrimaryButton onClick={confirm} disabled={!newPlate.trim() || busy}>
            {t("save")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      <Field label={t("vehiclePlate")}>
        <Readout mono>{data.plate}</Readout>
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
