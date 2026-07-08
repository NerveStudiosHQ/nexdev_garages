import React, { useEffect, useRef, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT } from "../lib/format"
import { Modal, PrimaryButton, OutlineButton } from "./ui"

/** Buyer-side confirmation for an incoming vehicle sale offer.
    Nothing is charged until the buyer accepts; closing without answering
    counts as a decline. */
export default function SellOfferModal({ open, data, onClose, flash }) {
  const t = makeT(data?.locale)
  const fmt = makeFormatters(data?.format)

  const [secondsLeft, setSecondsLeft] = useState(data?.timeoutSeconds ?? 30)
  const [busy, setBusy] = useState(false)
  const respondedRef = useRef(false)

  useEffect(() => {
    if (!open) return
    respondedRef.current = false
    setBusy(false)
    setSecondsLeft(data?.timeoutSeconds ?? 30)

    const timer = setInterval(() => {
      setSecondsLeft((s) => Math.max(0, s - 1))
    }, 1000)

    return () => {
      clearInterval(timer)
      // Closed without answering (Escape / overlay click) — decline so the
      // seller isn't left waiting for the timeout
      if (!respondedRef.current) {
        fetchNui("nex:sellOfferRespond", { accept: false }, { ok: true })
      }
    }
  }, [open, data])

  if (!data) return null

  const respond = async (accept) => {
    if (busy || respondedRef.current) return
    setBusy(true)
    respondedRef.current = true
    const resp = await fetchNui("nex:sellOfferRespond", { accept }, { ok: true })
    if (resp?.notice) flash(resp.notice)
    onClose()
  }

  const expired = secondsLeft <= 0

  return (
    <Modal
      open={open}
      onClose={() => respond(false)}
      title={t("sellOfferTitle")}
      footer={
        <>
          <PrimaryButton
            onClick={() => respond(true)}
            className={busy || expired ? "opacity-40 pointer-events-none" : ""}
          >
            {t("sellOfferAccept")} · {fmt.money(data.price)}
          </PrimaryButton>
          <OutlineButton muted onClick={() => respond(false)} className={busy ? "opacity-40 pointer-events-none" : ""}>
            {t("sellOfferDecline")}
          </OutlineButton>
        </>
      }
    >
      <div className="text-[13px] text-white/70 leading-relaxed">
        {t("sellOfferBody", data.sellerName)}
      </div>

      <div className="rounded-[10px] border border-white/[0.08] bg-white/[0.025] divide-y divide-white/[0.06]">
        <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
          <span className="text-white/50">{t("sellOfferVehicle")}</span>
          <span className="flex items-center gap-2 min-w-0">
            <span className="font-medium text-white/85 truncate">{data.vehicleName}</span>
            <span className="inline-flex items-center h-[21px] px-[7px] font-mono text-[11px] font-semibold text-black bg-white rounded-[6px] whitespace-nowrap">
              {data.plate}
            </span>
          </span>
        </div>
        <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
          <span className="text-white/50">{t("sellOfferPrice")}</span>
          <span className="font-mono text-[15px] font-semibold text-white">{fmt.money(data.price)}</span>
        </div>
      </div>

      <div className="text-[12px] text-white/40 text-center">
        {t("sellOfferExpiresIn", secondsLeft)}
      </div>
    </Modal>
  )
}
