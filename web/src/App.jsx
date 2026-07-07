import React, { useCallback, useEffect, useRef, useState } from "react"
import { AnimatePresence } from "motion/react"
import { fetchNui, useNuiEvent, isBrowser } from "./lib/nui"
import GarageScreen from "./components/GarageScreen"
import SpawnerScreen from "./components/SpawnerScreen"
import ImpoundLotModal from "./components/ImpoundLotModal"
import PrivateGaragesScreen from "./components/PrivateGaragesScreen"
import CustomGaragesScreen from "./components/CustomGaragesScreen"
import PlateModal from "./components/PlateModal"
import { Toast } from "./components/ui"
import { mockGarage, mockSpawner, mockImpoundLot, mockPrivGarages, mockCustomGarages, mockLocale } from "./lib/mock"

export default function App() {
  const [view, setView] = useState(null)
  const [hidden, setHidden] = useState(false)
  const toastTimer = useRef(null)
  const [toast, setToast] = useState(null)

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
          Press 1 — Garage · 2 — Job Spawner · 3 — Impound Modal · 4 — Private Garages · 5 — Plate Modal · 6 — Custom Garages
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
      </AnimatePresence>

      <ImpoundLotModal open={view?.type === "impoundLot"} data={view?.data} onClose={close} flash={flash} />
      <PlateModal open={view?.type === "plate"} data={view?.data} onClose={close} flash={flash} />

      <Toast notice={toast} position="top-center" />
    </div>
  )
}
