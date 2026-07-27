import React, { useEffect, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT } from "../lib/format"
import { Modal, PrimaryButton, OutlineButton, Field, TextInput, Select, Checkbox, Readout } from "./ui"

/** Police impound command flow: choose lot, reason, availability time, fee, retrievable. */
export default function ImpoundLotModal({ open, data, onClose, flash }) {
  const t = makeT(data?.locale)
  const fmt = makeFormatters(data?.format)

  const [lot, setLot] = useState("")
  const [reason, setReason] = useState("")
  const [timeHours, setTimeHours] = useState("0")
  const [fee, setFee] = useState("0")
  const [retrievable, setRetrievable] = useState(true)
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    if (open && data) {
      setLot(data.lots?.[0] || "")
      setReason("")
      setTimeHours(String(data.timeOptions?.[0] ?? 0))
      setFee("0")
      setRetrievable(true)
    }
  }, [open, data])

  if (!data) return null

  const hourLabel = (h) => {
    if (h === 0) return t("impoundAvailableImmediately")
    if (h < 24) return `${h} ${h === 1 ? t("hour") : t("hours")}`
    const d = h / 24
    return `${d} ${d === 1 ? t("day") : t("days")}`
  }

  const confirm = async () => {
    if (busy || !lot) return
    setBusy(true)
    const resp = await fetchNui(
      "nexdev_garages:nui:impound-confirm",
      {
        plate: data.plate,
        lot,
        reason,
        retrievable,
        timeHours: Number(timeHours),
        fee: Math.max(0, Number(fee) || 0),
      },
      { ok: true }
    )
    setBusy(false)
    if (resp.ok) onClose()
    else if (resp.notice) flash(resp.notice)
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      icon="warning"
      title={t("impoundVehicle")}
      // 460 rather than the 400 default: the time/cost pair sits in a 2-column
      // grid and "Available immediately" truncates at the narrower width.
      width={460}
      footer={
        <>
          <PrimaryButton onClick={confirm} disabled={busy || !lot}>
            {t("impoundVehicle")}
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

      <Field label={t("impound")}>
        <Select value={lot} onChange={setLot}>
          {(data.lots || []).map((l) => (
            <option key={l} value={l}>
              {l}
            </option>
          ))}
        </Select>
      </Field>

      <Field label={t("impoundReasonField")}>
        <TextInput value={reason} onChange={setReason} placeholder="…" />
      </Field>

      <div className="grid grid-cols-2 gap-3">
        <Field label={t("impoundTime")}>
          <Select value={timeHours} onChange={setTimeHours}>
            {(data.timeOptions || [0]).map((h) => (
              <option key={h} value={h}>
                {hourLabel(h)}
              </option>
            ))}
          </Select>
        </Field>
        <Field label={`${t("impoundCost")} (${fmt.money(Number(fee) || 0)})`}>
          <TextInput value={fee} onChange={(v) => setFee(v.replace(/[^0-9]/g, ""))} mono placeholder="0" />
        </Field>
      </div>

      <div className="ox-card-static px-3.5 py-3">
        <Checkbox
          checked={retrievable}
          onToggle={() => setRetrievable(!retrievable)}
          label={t("impoundRetrievableByOwner")}
        />
      </div>
    </Modal>
  )
}
