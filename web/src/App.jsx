import React, { useCallback, useEffect, useRef, useState } from "react"
import { AnimatePresence } from "motion/react"
import { fetchNui, useNuiEvent, isBrowser } from "./lib/nui"
import GarageScreen, { RenameModal, TransferModal, ShareModal, SellModal } from "./components/GarageScreen"
import SpawnerScreen from "./components/SpawnerScreen"
import ImpoundLotModal from "./components/ImpoundLotModal"
import PrivateGaragesScreen from "./components/PrivateGaragesScreen"
import CustomGaragesScreen from "./components/CustomGaragesScreen"
import AuditLogScreen from "./components/AuditLogScreen"
import PlateModal from "./components/PlateModal"
import SellOfferModal from "./components/SellOfferModal"
import CinematicOverlay, { CinematicWipe } from "./components/CinematicOverlay"
import { Toast } from "./components/ui"
import { makeFormatters, makeT } from "./lib/format"
import { mockGarage, mockSpawner, mockImpoundLot, mockPrivGarages, mockCustomGarages, mockSellOffer, mockCinematic, mockAuditLog, mockLocale } from "./lib/mock"

/** "#RRGGBB" / "#RGB" -> "r g b" triplet for the CSS accent variables. */
function hexToTriplet(hex) {
  if (typeof hex !== "string") return null
  const m = hex.trim().match(/^#?([0-9a-f]{3}|[0-9a-f]{6})$/i)
  if (!m) return null
  let h = m[1]
  if (h.length === 3) h = h.split("").map((c) => c + c).join("")
  const n = parseInt(h, 16)
  return `${(n >> 16) & 255} ${(n >> 8) & 255} ${n & 255}`
}

function applyUiTheme(ui) {
  if (!ui) return
  const root = document.documentElement
  const accent = hexToTriplet(ui.accent)
  const accentText = hexToTriplet(ui.accentText)
  if (accent) root.style.setProperty("--nexdev-accent", accent)
  if (accentText) root.style.setProperty("--nexdev-accent-text", accentText)
}

/** Hosts the classic action modals (rename / transfer / share / sell) over
    the cinematic scene. The Lua side grants NUI focus while one is open and
    refreshes the cinematic when it reports back via nexdev_garages:nui:cinematic-modal-closed. */
function CinematicActionModals({ cineModal, onClose, flash }) {
  if (!cineModal) return null

  const t = makeT(cineModal.locale)
  const fmt = makeFormatters(cineModal.format)
  const done = (notice) => {
    if (notice) flash(notice)
    onClose()
  }

  return (
    <>
      {cineModal.kind === "rename" && (
        <RenameModal
          vehicle={cineModal.vehicle}
          t={t}
          onClose={onClose}
          onSaved={(_plate, _patch, notice) => done(notice)}
        />
      )}
      {cineModal.kind === "transfer" && (
        <TransferModal
          vehicle={cineModal.vehicle}
          garageId={cineModal.garageId}
          onClose={onClose}
          onDone={(_plate, notice) => done(notice)}
          t={t}
          fmt={fmt}
          transfers={cineModal.transfers}
        />
      )}
      {cineModal.kind === "share" && (
        <ShareModal vehicle={cineModal.vehicle} onClose={onClose} onDone={(notice) => done(notice)} t={t} />
      )}
      {cineModal.kind === "sell" && (
        <SellModal
          vehicle={cineModal.vehicle}
          onClose={onClose}
          onDone={(_plate, notice) => done(notice)}
          t={t}
          fmt={fmt}
        />
      )}
    </>
  )
}

export default function App() {
  const [view, setView] = useState(null)
  const [hidden, setHidden] = useState(false)
  const toastTimer = useRef(null)
  const [toast, setToast] = useState(null)
  const [wipe, setWipe] = useState(null)
  const [cineActions, setCineActions] = useState(null) // actions drawer inside the cinematic
  const [cineModal, setCineModal] = useState(null) // action modal over the cinematic (owns NUI focus)

  // The intro slice wipe lives outside the view state so it can cover the
  // transition into the cinematic; it self-clears after the animation
  useEffect(() => {
    if (!wipe) return
    const timer = setTimeout(() => setWipe(null), 1700)
    return () => clearTimeout(timer)
  }, [wipe])

  const closeCineModal = useCallback(() => {
    setCineModal(null)
    fetchNui("nexdev_garages:nui:cinematic-modal-closed")
  }, [])

  // Apply the config-driven accent color whenever a screen opens
  useEffect(() => {
    applyUiTheme(view?.data?.ui)
  }, [view])

  const flash = useCallback((text) => {
    setToast({ text, key: Date.now() })
    clearTimeout(toastTimer.current)
    toastTimer.current = setTimeout(() => setToast(null), 2600)
  }, [])

  const close = useCallback(() => {
    setView(null)
    setToast(null)
    fetchNui("nexdev_garages:nui:close")
  }, [])

  useNuiEvent("nexdev_garages:nui:open-garage", (data) => setView({ type: "garage", data }))
  useNuiEvent("nexdev_garages:nui:open-spawner", (data) => setView({ type: "spawner", data }))
  useNuiEvent("nexdev_garages:nui:open-impound-lot", (data) => setView({ type: "impoundLot", data }))
  useNuiEvent("nexdev_garages:nui:open-private-garages", (data) => setView({ type: "privGarages", data }))
  useNuiEvent("nexdev_garages:nui:open-custom-garages", (data) => setView({ type: "customGarages", data }))
  useNuiEvent("nexdev_garages:nui:open-audit-log", (data) => setView({ type: "auditLog", data }))
  useNuiEvent("nexdev_garages:nui:open-plate-modal", (data) => setView({ type: "plate", data }))
  useNuiEvent("nexdev_garages:nui:open-sell-offer", (data) => setView({ type: "sellOffer", data }))
  useNuiEvent("nexdev_garages:nui:sell-offer-ended", () => setView((v) => (v?.type === "sellOffer" ? null : v)))
  useNuiEvent("nexdev_garages:nui:cinematic-update", (data) => setView({ type: "cinematic", data }))
  useNuiEvent("nexdev_garages:nui:cinematic-close", () => {
    setCineActions(null)
    setCineModal(null)
    setView((v) => (v?.type === "cinematic" ? null : v))
  })
  useNuiEvent("nexdev_garages:nui:cinematic-actions", (data) => setCineActions(data?.open ? data : null))
  useNuiEvent("nexdev_garages:nui:cinematic-modal", (data) => setCineModal(data))
  useNuiEvent("nexdev_garages:nui:cinematic-wipe", (data) => {
    applyUiTheme(data?.ui) // the wipe renders before any view carries the theme
    setWipe(Date.now())
  })
  useNuiEvent("nexdev_garages:nui:close", () => {
    setView(null)
    setToast(null)
    setHidden(false)
    setCineActions(null)
    setCineModal(null)
  })
  useNuiEvent("nexdev_garages:nui:hide", () => setHidden(true))
  useNuiEvent("nexdev_garages:nui:toast", (data) => {
    if (data?.text) flash(data.text)
  })

  useNuiEvent("nexdev_garages:nui:show", () => setHidden(false))

  useEffect(() => {
    const onKey = (e) => {
      if (e.key === "Escape" && cineModal) {
        // A cinematic action modal owns the focus — only close the modal
        closeCineModal()
        return
      }
      if (e.key === "Escape" && view) close()

      // Browser-only shortcuts to preview each screen
      if (isBrowser && !view) {
        if (e.key === "1") setView({ type: "garage", data: mockGarage })
        if (e.key === "2") setView({ type: "spawner", data: mockSpawner })
        if (e.key === "3") setView({ type: "impoundLot", data: mockImpoundLot })
        if (e.key === "4") setView({ type: "privGarages", data: mockPrivGarages })
        if (e.key === "5") setView({ type: "plate", data: { plate: "APX4402", locale: mockLocale } })
        if (e.key === "6") setView({ type: "customGarages", data: mockCustomGarages })
        if (e.key === "7") setView({ type: "sellOffer", data: mockSellOffer })
        if (e.key === "8") {
          setWipe(Date.now())
          setTimeout(() => setView({ type: "cinematic", data: mockCinematic }), 550)
        }
        if (e.key === "9") setView({ type: "auditLog", data: mockAuditLog })
      }
    }
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [view, close, cineModal, closeCineModal])

  return (
    <div
      id="nexdev-app-root"
      className={`w-full h-full flex items-center justify-center font-sans text-ox-text overflow-hidden relative ${
        isBrowser ? "browser-bg" : ""
      } ${hidden ? "invisible pointer-events-none" : ""}`}
    >
      {isBrowser && !view && (
        <div className="text-ox-dim text-[13px] font-medium">
          Press 1 — Garage · 2 — Job Spawner · 3 — Impound Modal · 4 — Private Garages · 5 — Plate Modal · 6 — Custom
          Garages · 7 — Sell Offer · 8 — Cinematic · 9 — Garage Log
        </div>
      )}

      <AnimatePresence mode="wait">
        {view?.type === "garage" && <GarageScreen key="garage" data={view.data} onClose={close} flash={flash} />}
        {view?.type === "spawner" && <SpawnerScreen key="spawner" data={view.data} onClose={close} flash={flash} />}
        {view?.type === "privGarages" && (
          <PrivateGaragesScreen key="priv" data={view.data} onClose={close} flash={flash} />
        )}
        {view?.type === "customGarages" && (
          <CustomGaragesScreen key="custom" data={view.data} onClose={close} flash={flash} />
        )}
        {view?.type === "auditLog" && (
          <AuditLogScreen key="audit" data={view.data} onClose={close} flash={flash} />
        )}
        {view?.type === "cinematic" && <CinematicOverlay key="cinematic" data={view.data} actions={cineActions} />}
      </AnimatePresence>

      <ImpoundLotModal open={view?.type === "impoundLot"} data={view?.data} onClose={close} flash={flash} />
      <PlateModal open={view?.type === "plate"} data={view?.data} onClose={close} flash={flash} />
      <SellOfferModal open={view?.type === "sellOffer"} data={view?.data} onClose={close} flash={flash} />

      <CinematicActionModals cineModal={cineModal} onClose={closeCineModal} flash={flash} />

      {wipe && <CinematicWipe key={wipe} />}

      <Toast notice={toast} position="top-center" />
    </div>
  )
}
