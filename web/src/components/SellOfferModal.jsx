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
        fetchNui("nexdev_garages:nui:sell-offer-respond", { accept: false }, { ok: true })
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
    const resp = await fetchNui("nexdev_garages:nui:sell-offer-respond", { accept, paymentMethod }, { ok: true })
    if (resp?.notice) flash(resp.notice)
    onClose()
  }

  const expired = secondsLeft <= 0
  const disabled = busy || expired

  return (
    <Modal
      open={open}
      onClose={() => respond(false)}
      icon="dollar"
      title={t("sellOfferTitle")}
      /* Payment choices stack full-width rather than sitting in the usual
         right-aligned footer row: four money buttons never fit on one line at
         this width, and letting them wrap produced a ragged three-row block. */
      footer={
        <div className="flex flex-col gap-2 w-full">
          {useChoice ? (
            <>
              <PrimaryButton
                className="!w-full"
                onClick={() => respond(true, "cash")}
                disabled={disabled || !cashOk}
              >
                {t("sellOfferPayCash")} · {fmt.money(price)}
              </PrimaryButton>
              <PrimaryButton
                className="!w-full"
                onClick={() => respond(true, "bank")}
                disabled={disabled || !bankOk}
              >
                {t("sellOfferPayBank")} · {fmt.money(price)}
              </PrimaryButton>
              {allowSplit && (
                <OutlineButton
                  className="!w-full"
                  onClick={() => respond(true, "split")}
                  disabled={disabled || !splitOk || cashOk || bankOk}
                >
                  {t("sellOfferPaySplit")} · {fmt.money(price)}
                </OutlineButton>
              )}
            </>
          ) : (
            <PrimaryButton
              className="!w-full"
              onClick={() => respond(true, "auto")}
              disabled={disabled || (!cashOk && !bankOk && !splitOk)}
            >
              {t("sellOfferAccept")} · {fmt.money(price)}
            </PrimaryButton>
          )}
          <OutlineButton className="!w-full" muted onClick={() => respond(false)} disabled={busy}>
            {t("sellOfferDecline")}
          </OutlineButton>
        </div>
      }
    >
      <div className="text-[13px] font-medium text-ox-subtle leading-relaxed">
        {t("sellOfferBody", data.sellerName)}
      </div>

      <div className="ox-card-static divide-y divide-ox-border">
        <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
          <span className="text-ox-muted flex-shrink-0">{t("sellOfferVehicle")}</span>
          <span className="flex items-center gap-2 min-w-0">
            <span className="font-semibold text-ox-subtle truncate">{data.vehicleName}</span>
            <span className="ox-plate flex-shrink-0">{data.plate}</span>
          </span>
        </div>
        <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
          <span className="text-ox-muted">{t("sellOfferPrice")}</span>
          <span className="font-mono text-[15px] font-bold text-ox-bright tabular-nums">{fmt.money(price)}</span>
        </div>
        {useChoice && (
          <>
            <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
              <span className="text-ox-muted">{t("sellOfferBalanceCash")}</span>
              <span className={`font-mono font-semibold tabular-nums ${cashOk ? "text-emerald-300" : "text-ox-muted"}`}>
                {fmt.money(cash)}
              </span>
            </div>
            <div className="flex items-center justify-between gap-3 px-4 py-[11px] text-[12.5px]">
              <span className="text-ox-muted">{t("sellOfferBalanceBank")}</span>
              <span className={`font-mono font-semibold tabular-nums ${bankOk ? "text-emerald-300" : "text-ox-muted"}`}>
                {fmt.money(bank)}
              </span>
            </div>
          </>
        )}
      </div>

      {/* Countdown doubles as the urgency cue — it turns to a danger note in
          the last five seconds rather than silently hitting zero. */}
      <div className={secondsLeft <= 5 ? "ox-note-danger justify-center" : "ox-note justify-center"}>
        {t("sellOfferExpiresIn", secondsLeft)}
      </div>
    </Modal>
  )
}
