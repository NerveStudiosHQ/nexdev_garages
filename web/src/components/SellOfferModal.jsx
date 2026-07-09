import React, { useEffect, useRef, useState } from "react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT } from "../lib/format"
import { Modal, PrimaryButton, OutlineButton } from "./ui"

/** Buyer-side confirmation for an incoming vehicle sale offer.
    Nothing is charged until the buyer accepts and picks a payment method. */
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
      if (!respondedRef.current) {
        fetchNui("nex:sellOfferRespond", { accept: false }, { ok: true })
      }
    }
  }, [open, data])

  if (!data) return null

  const cash = data.balances?.cash ?? 0
  const bank = data.balances?.bank ?? 0
  const price = data.price ?? 0
  const useChoice = data.buyerPayment !== "auto"
  const allowSplit = data.allowSplitPayment !== false

  const cashOk = cash >= price
  const bankOk = bank >= price
  const splitOk = allowSplit && cash + bank >= price

  const respond = async (accept, paymentMethod) => {
    if (busy || respondedRef.current) return
    setBusy(true)
    respondedRef.current = true
    const resp = await fetchNui("nex:sellOfferRespond", { accept, paymentMethod }, { ok: true })
    if (resp?.notice) flash(resp.notice)
    onClose()
  }

  const expired = secondsLeft <= 0
  const disabled = busy || expired

  return (
    <Modal
      open={open}
      onClose={() => respond(false)}
      title={t("sellOfferTitle")}
      footer={
        useChoice ? (
          <>
            <PrimaryButton
              onClick={() => respond(true, "cash")}
              className={disabled || !cashOk ? "opacity-40 pointer-events-none" : ""}
            >
              {t("sellOfferPayCash")} · {fmt.money(price)}
            </PrimaryButton>
            <PrimaryButton
              onClick={() => respond(true, "bank")}
              className={disabled || !bankOk ? "opacity-40 pointer-events-none" : ""}
            >
              {t("sellOfferPayBank")} · {fmt.money(price)}
            </PrimaryButton>
            {allowSplit && (
              <OutlineButton
                onClick={() => respond(true, "split")}
                className={disabled || !splitOk || (cashOk || bankOk) ? "opacity-40 pointer-events-none" : ""}
              >
                {t("sellOfferPaySplit")} · {fmt.money(price)}
              </OutlineButton>
            )}
            <OutlineButton muted onClick={() => respond(false)} className={busy ? "opacity-40 pointer-events-none" : ""}>
              {t("sellOfferDecline")}
            </OutlineButton>
          </>
        ) : (
          <>
            <PrimaryButton
              onClick={() => respond(true, "auto")}
              className={disabled || (!cashOk && !bankOk && !splitOk) ? "opacity-40 pointer-events-none" : ""}
            >
              {t("sellOfferAccept")} · {fmt.money(price)}
            </PrimaryButton>
            <OutlineButton muted onClick={() => respond(false)} className={busy ? "opacity-40 pointer-events-none" : ""}>
              {t("sellOfferDecline")}
            </OutlineButton>
          </>
        )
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
          <span className="font-mono text-[15px] font-semibold text-white">{fmt.money(price)}</span>
        </div>
        {useChoice && (
          <>
            <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
              <span className="text-white/50">{t("sellOfferBalanceCash")}</span>
              <span className={`font-mono ${cashOk ? "text-emerald-300/90" : "text-white/70"}`}>{fmt.money(cash)}</span>
            </div>
            <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
              <span className="text-white/50">{t("sellOfferBalanceBank")}</span>
              <span className={`font-mono ${bankOk ? "text-emerald-300/90" : "text-white/70"}`}>{fmt.money(bank)}</span>
            </div>
          </>
        )}
      </div>

      <div className="text-[12px] text-white/40 text-center">
        {t("sellOfferExpiresIn", secondsLeft)}
      </div>
    </Modal>
  )
}
