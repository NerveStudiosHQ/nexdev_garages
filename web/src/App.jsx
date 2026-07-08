import React, { useCallback, useEffect, useRef, useState } from "react"
import { AnimatePresence } from "motion/react"
import { fetchNui, useNuiEvent, isBrowser } from "./lib/nui"
import GarageScreen from "./components/GarageScreen"
import SpawnerScreen from "./components/SpawnerScreen"
import ImpoundLotModal from "./components/ImpoundLotModal"
import PrivateGaragesScreen from "./components/PrivateGaragesScreen"
import CustomGaragesScreen from "./components/CustomGaragesScreen"
import PlateModal from "./components/PlateModal"
import SellOfferModal from "./components/SellOfferModal"
import CinematicOverlay from "./components/CinematicOverlay"
import { Toast } from "./components/ui"
import { mockGarage, mockSpawner, mockImpoundLot, mockPrivGarages, mockCustomGarages, mockSellOffer, mockCinematic, mockLocale } from "./lib/mock"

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

export default function App() {
  const [view, setView] = useState(null)
  const [hidden, setHidden] = useState(false)
  const toastTimer = useRef(null)
  const [toast, setToast] = useState(null)

  // Apply the config-driven accent color whenever a screen opens
  useEffect(() => {
    const ui = view?.data?.ui
    if (!ui) return
    const root = document.documentElement
    const accent = hexToTriplet(ui.accent)
    const accentText = hexToTriplet(ui.accentText)
    if (accent) root.style.setProperty("--nex-accent", accent)
    if (accentText) root.style.setProperty("--nex-accent-text", accentText)
  }, [view])

  const flash = useCallback((text) => {
    setToast({ text, key: Date.now() })
    clearTimeout(toastTimer.current)
    toastTimer.current = setTimeout(() => setToast(null), 2600)
  }, [])

  const close = useCallback(() => {
    setView(null)
    setToast(null)
    fetchNui("nex:close")
  }, [])

  useNuiEvent("nex:openGarage", (data) => setView({ type: "garage", data }))
  useNuiEvent("nex:openSpawner", (data) => setView({ type: "spawner", data }))
  useNuiEvent("nex:openImpoundLot", (data) => setView({ type: "impoundLot", data }))
  useNuiEvent("nex:openPrivateGarages", (data) => setView({ type: "privGarages", data }))
  useNuiEvent("nex:openCustomGarages", (data) => setView({ type: "customGarages", data }))
  useNuiEvent("nex:openPlateModal", (data) => setView({ type: "plate", data }))
  useNuiEvent("nex:openSellOffer", (data) => setView({ type: "sellOffer", data }))
  useNuiEvent("nex:sellOfferEnded", () => setView((v) => (v?.type === "sellOffer" ? null : v)))
  useNuiEvent("nex:cinematicUpdate", (data) => setView({ type: "cinematic", data }))
  useNuiEvent("nex:cinematicClose", () => setView((v) => (v?.type === "cinematic" ? null : v)))
  useNuiEvent("nex:close", () => {
    setView(null)
    setToast(null)
    setHidden(false)
  })
  useNuiEvent("nex:hide", () => setHidden(true))
  useNuiEvent("nex:toast", (data) => {
    if (data?.text) flash(data.text)
  })

  useNuiEvent("nex:show", () => setHidden(false))

  useEffect(() => {
    const onKey = (e) => {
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
        if (e.key === "8") setView({ type: "cinematic", data: mockCinematic })
      }
    }
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [view, close])

  return (
    <div
      className={`w-full h-full flex items-center justify-center text-white overflow-hidden relative ${
        isBrowser ? "browser-bg" : ""
      } ${hidden ? "invisible pointer-events-none" : ""}`}
    >
      {isBrowser && !view && (
        <div className="text-white/40 text-[13px] font-medium">
          Press 1 — Garage · 2 — Job Spawner · 3 — Impound Modal · 4 — Private Garages · 5 — Plate Modal · 6 — Custom
          Garages · 7 — Sell Offer · 8 — Cinematic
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
        {view?.type === "cinematic" && <CinematicOverlay key="cinematic" data={view.data} />}
      </AnimatePresence>

      <ImpoundLotModal open={view?.type === "impoundLot"} data={view?.data} onClose={close} flash={flash} />
      <PlateModal open={view?.type === "plate"} data={view?.data} onClose={close} flash={flash} />
      <SellOfferModal open={view?.type === "sellOffer"} data={view?.data} onClose={close} flash={flash} />

      <Toast notice={toast} position="top-center" />
    </div>
  )
}
