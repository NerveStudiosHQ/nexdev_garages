import React, { useMemo, useState } from "react"
import { motion, AnimatePresence } from "motion/react"
import { fetchNui } from "../lib/nui"
import { makeFormatters, makeT, initials } from "../lib/format"
import {
  Panel,
  PrimaryButton,
  OutlineButton,
  ActionGroup,
  GroupButton,
  VehicleStatsPanel,
  DetailRow,
  Modal,
  Select,
  EmptyState,
  Field,
  TextInput,
} from "./ui"
import { Icon } from "./icons"
import { mockTransferOptions, mockShareOptions } from "../lib/mock"

const PER_PAGE = 50
const STATE_FILTERS = ["all", "here", "out", "elsewhere"]

export default function GarageScreen({ data, onClose, flash }) {
  const {
    garageId,
    garageLabel,
    garageType,
    vehicleType,
    canGoInside,
    isImpoundWhitelisted,
    vehicles: initialVehicles,
    transfers,
    returnCost,
    capacity,
    features,
    vehicleClassesEnabled,
    garageVehicleClasses,
    garageVehicleClassLabels,
    locale,
    format,
  } = data

  const t = makeT(locale)
  const fmt = makeFormatters(format)

  const [vehicles, setVehicles] = useState(initialVehicles || [])
  const [search, setSearch] = useState("")
  const [stateFilter, setStateFilter] = useState("all")
  const [expandedPlate, setExpandedPlate] = useState(null)
  const [page, setPage] = useState(0)
  const [transferFor, setTransferFor] = useState(null)
  const [renameFor, setRenameFor] = useState(null)
  const [shareFor, setShareFor] = useState(null)
  const [sellFor, setSellFor] = useState(null)
  const [busy, setBusy] = useState(false)

  const isImpound = garageType === "impound"
  const showStoreFee = capacity?.storeFee > 0 && !isImpound
  const showClassInfo = vehicleClassesEnabled && garageVehicleClasses?.length > 0

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase()
    let list = vehicles

    if (q) {
      list = list.filter((v) => v.name.toLowerCase().includes(q) || v.plate.toLowerCase().includes(q))
    }

    if (stateFilter !== "all") {
      list = list.filter((v) => v.state === stateFilter)
    }

    return [...list].sort((a, b) => {
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1
      return a.name.localeCompare(b.name)
    })
  }, [vehicles, search, stateFilter])

  const pages = Math.max(1, Math.ceil(filtered.length / PER_PAGE))
  const pageItems = filtered.slice(page * PER_PAGE, (page + 1) * PER_PAGE)

  const removeVehicle = (plate) => setVehicles((list) => list.filter((v) => v.plate !== plate))

  const updateVehicle = (plate, patch) => {
    setVehicles((list) => list.map((v) => (v.plate === plate ? { ...v, ...patch } : v)))
  }

  const takeOut = async (v) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui("nex:takeOut", { plate: v.plate }, { ok: true })
    setBusy(false)
    if (resp.ok) {
      removeVehicle(v.plate)
    } else if (resp.notice) {
      flash(resp.notice)
    }
  }

  const track = async (v) => {
    await fetchNui("nex:track", { plate: v.plate }, { ok: true })
  }

  const togglePin = async (v) => {
    const resp = await fetchNui("nex:pinVehicle", { plate: v.plate, pinned: !v.pinned }, { ok: true, pinned: !v.pinned })
    if (resp.ok) updateVehicle(v.plate, { pinned: resp.pinned })
  }

  const repair = async (v) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui("nex:repairVehicle", { plate: v.plate }, { ok: true, engine: 100, body: 100, repairCost: 0, needsService: false })
    setBusy(false)
    if (resp.ok) {
      updateVehicle(v.plate, {
        engine: resp.engine ?? 100,
        body: resp.body ?? 100,
        repairCost: 0,
        needsService: false,
        canRepair: false,
      })
      if (resp.notice) flash(resp.notice)
    } else if (resp.notice) {
      flash(resp.notice)
    }
  }

  const goInside = async () => {
    await fetchNui("nex:goInside", {}, { ok: true })
  }

  const returnToOwner = async (v) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui("nex:impoundReturnToOwner", { plate: v.plate }, { ok: true })
    setBusy(false)
    if (resp.ok) removeVehicle(v.plate)
    else if (resp.notice) flash(resp.notice)
  }

  return (
    <Panel
      icon={isImpound ? <Icon name="warning" className="w-[18px] h-[18px]" /> : <Icon name="garage" className="w-[18px] h-[18px]" />}
      title={garageLabel || garageId}
      onClose={onClose}
      footerLeft={
        capacity?.max > 0
          ? `${filtered.length} ${t("vehicles")} · ${capacity.used}/${capacity.max}`
          : `${filtered.length} ${t("vehicles")}`
      }
    >
      {/* Search row */}
      <div className="flex items-center gap-[10px] px-5 py-[14px] border-b border-white/[0.06] flex-shrink-0">
        <div className="flex items-center gap-[10px] flex-1 bg-white/5 border border-white/10 rounded-[10px] px-[14px] h-10 focus-within:border-white/30 transition-colors">
          <Icon name="search" className="w-4 h-4 text-white/40 flex-shrink-0" />
          <input
            value={search}
            onChange={(e) => {
              setSearch(e.target.value)
              setPage(0)
            }}
            placeholder={t("search")}
            className="bg-transparent border-none text-white font-sans text-[13.5px] font-medium w-full"
          />
        </div>
        {!isImpound && (
          <Select
            className="w-[150px] flex-shrink-0"
            value={stateFilter}
            onChange={(v) => {
              setStateFilter(v)
              setPage(0)
            }}
          >
            {STATE_FILTERS.map((f) => (
              <option key={f} value={f}>
                {t(`filter${f.charAt(0).toUpperCase()}${f.slice(1)}`)}
              </option>
            ))}
          </Select>
        )}
        {canGoInside && !isImpound && (
          <PrimaryButton onClick={goInside} className="flex-shrink-0">
            <Icon name="arrow-enter" className="w-4 h-4" />
            <span>{t("goInside")}</span>
          </PrimaryButton>
        )}
      </div>

      {(showStoreFee || showClassInfo) && (
        <div className="flex flex-wrap items-center gap-x-2 gap-y-1 px-5 py-[9px] border-b border-white/[0.06] bg-white/[0.015] text-[11.5px] text-white/45 flex-shrink-0">
          {showStoreFee && (
            <span>
              {t("garageStoreFee")}: <span className="font-medium text-white/70">{fmt.money(capacity.storeFee)}</span>
            </span>
          )}
          {showStoreFee && showClassInfo && <span className="text-white/25">·</span>}
          {showClassInfo && (
            <span>
              {t("vehicleClasses")}:{" "}
              <span className="font-medium text-white/70">
                {(garageVehicleClassLabels || garageVehicleClasses).join(", ")}
              </span>
            </span>
          )}
        </div>
      )}

      {/* Vehicle list */}
      <div className="flex-1 overflow-y-auto min-h-0 flex flex-col">
        {pageItems.map((v) => (
          <VehicleRow
            key={v.plate}
            v={v}
            t={t}
            fmt={fmt}
            garageLabel={garageLabel || garageId}
            garageType={garageType}
            vehicleType={vehicleType}
            isImpoundWhitelisted={isImpoundWhitelisted}
            transfers={transfers}
            features={features}
            returnCost={returnCost}
            expanded={expandedPlate === v.plate}
            onToggle={() => setExpandedPlate(expandedPlate === v.plate ? null : v.plate)}
            onTakeOut={() => takeOut(v)}
            onTrack={() => track(v)}
            onTransfer={() => setTransferFor(v)}
            onRename={() => setRenameFor(v)}
            onShare={() => setShareFor(v)}
            onSell={() => setSellFor(v)}
            onPin={() => togglePin(v)}
            onRepair={() => repair(v)}
            onReturnToOwner={() => returnToOwner(v)}
          />
        ))}

        {filtered.length === 0 && (
          <EmptyState
            icon={search.trim() ? "search" : isImpound ? "warning" : "car"}
            title={
              search.trim()
                ? t("noSearchResults")
                : isImpound
                  ? t("impoundNoVehicles")
                  : t("noVehicles")
            }
            description={search.trim() ? t("noSearchResultsHint") : isImpound ? undefined : t("noVehiclesHint")}
          />
        )}

        {pages > 1 && (
          <div className="flex items-center justify-center gap-3 py-3 text-[12px] text-white/60">
            <span
              onClick={() => setPage(Math.max(0, page - 1))}
              className={`cursor-pointer px-2 py-1 rounded hover:bg-white/[0.06] ${page === 0 ? "opacity-30 pointer-events-none" : ""}`}
            >
              ← {t("previous")}
            </span>
            <span className="font-mono">
              {t("page")} {page + 1} {t("of")} {pages}
            </span>
            <span
              onClick={() => setPage(Math.min(pages - 1, page + 1))}
              className={`cursor-pointer px-2 py-1 rounded hover:bg-white/[0.06] ${page >= pages - 1 ? "opacity-30 pointer-events-none" : ""}`}
            >
              {t("next")} →
            </span>
          </div>
        )}
      </div>

      <RenameModal
        vehicle={renameFor}
        t={t}
        onClose={() => setRenameFor(null)}
        onSaved={(plate, patch, notice) => {
          if (plate && patch) {
            setRenameFor(null)
            updateVehicle(plate, patch)
          }
          if (notice) flash(notice)
        }}
      />

      <TransferModal
        vehicle={transferFor}
        garageId={garageId}
        onClose={() => setTransferFor(null)}
        onDone={(plate, notice, meta) => {
          setTransferFor(null)
          if (meta?.type === "garage" && plate) {
            updateVehicle(plate, {
              state: meta.toGarageId === garageId ? "here" : "elsewhere",
              location: meta.toGarageId,
            })
          } else if (plate) {
            removeVehicle(plate)
          }
          if (notice) flash(notice)
        }}
        t={t}
        fmt={fmt}
        transfers={transfers}
      />

      <ShareModal
        vehicle={shareFor}
        onClose={() => setShareFor(null)}
        onDone={(notice) => {
          setShareFor(null)
          if (notice) flash(notice)
        }}
        t={t}
      />

      <SellModal
        vehicle={sellFor}
        onClose={() => setSellFor(null)}
        onDone={(plate, notice) => {
          setSellFor(null)
          if (plate) removeVehicle(plate)
          if (notice) flash(notice)
        }}
        t={t}
        fmt={fmt}
      />
    </Panel>
  )
}

function VehicleRow({
  v,
  t,
  fmt,
  garageLabel,
  garageType,
  vehicleType,
  isImpoundWhitelisted,
  transfers,
  features,
  returnCost,
  expanded,
  onToggle,
  onTakeOut,
  onTrack,
  onTransfer,
  onRename,
  onShare,
  onSell,
  onPin,
  onRepair,
  onReturnToOwner,
}) {
  const impounded = v.state === "impounded"
  const out = v.state === "out"
  const here = v.state === "here"
  const elsewhere = v.state === "elsewhere"
  const imp = v.impound || {}
  const now = Date.now()
  const impoundLocked = impounded && ((imp.availableAt || 0) > now || !imp.retrievable) && !isImpoundWhitelisted
  const needsService = v.needsService
  const financeBlocked = v.financeBlocked || v.financed

  const canTransfer =
    !impounded &&
    !out &&
    v.canTransfer &&
    garageType !== "impound" &&
    garageType !== "job" &&
    garageType !== "gang" &&
    (transfers?.betweenGarages || transfers?.betweenPlayers)

  let primaryLabel = null
  let primaryAction = null

  if (impounded) {
    if (isImpoundWhitelisted) {
      primaryLabel = t("vehicleTakeOut")
      primaryAction = onTakeOut
    } else if (!impoundLocked) {
      primaryLabel = imp.fee > 0 ? `${t("vehicleTakeOut")} · ${fmt.money(imp.fee)}` : t("vehicleTakeOut")
      primaryAction = onTakeOut
    }
  } else if (out) {
    primaryLabel = returnCost > 0 ? `${t("vehicleReturnAndTakeOut")} · ${fmt.money(returnCost)}` : t("vehicleReturnAndTakeOut")
    primaryAction = onTakeOut
  } else if (here) {
    if (!financeBlocked) {
      primaryLabel = t("vehicleTakeOut")
      primaryAction = onTakeOut
    }
  } else if (elsewhere && canTransfer) {
    primaryLabel = t("vehicleTransfer")
    primaryAction = onTransfer
  }

  // Management actions render as one joined ActionGroup instead of loose pills.
  const secondaryActions = [
    v.canPin && features?.pins && { key: "pin", label: v.pinned ? t("unpinVehicle") : t("pinVehicle"), onClick: onPin },
    canTransfer && !elsewhere && { key: "transfer", label: `${t("vehicleTransfer")}…`, onClick: onTransfer },
    v.canShare && features?.share && { key: "share", label: `${t("shareVehicle")}…`, onClick: onShare },
    v.canSell && features?.sell && here && { key: "sell", label: `${t("sellVehicle")}…`, onClick: onSell },
    v.canRename && { key: "rename", label: t("renameVehicle"), onClick: onRename },
    impounded && isImpoundWhitelisted && { key: "return", label: t("vehicleReturnToOwnersGarage"), onClick: onReturnToOwner },
  ].filter(Boolean)

  return (
    <div className="border-b border-white/5 flex-shrink-0">
      {/* Row */}
      <div
        onClick={onToggle}
        className={`flex items-center gap-[14px] px-5 py-[14px] cursor-pointer transition-colors hover:bg-white/[0.04] ${
          expanded ? "bg-white/[0.04]" : ""
        }`}
      >
        <div className="w-[86px] h-[50px] rounded-lg border border-white/[0.08] thumb-stripes flex items-center justify-center flex-shrink-0 text-[20px] font-bold text-white/[0.22] overflow-hidden relative">
          {v.pinned && (
            <span className="absolute top-1 left-1 text-accent-text bg-accent rounded-[4px] p-[3px]">
              <Icon name="star" className="w-[9px] h-[9px] fill-current" strokeWidth={1.5} />
            </span>
          )}
          {v.image ? (
            <img
              src={v.image}
              alt=""
              className="w-full h-full object-contain"
              onError={(e) => (e.target.style.display = "none")}
            />
          ) : (
            initials(v.name)
          )}
        </div>

        <div className="flex flex-col gap-[7px] flex-1 min-w-0">
          <div className="text-[14.5px] font-semibold whitespace-nowrap overflow-hidden text-ellipsis">{v.name}</div>
          <div className="flex items-center gap-2">
            <span className="inline-flex items-center h-[21px] px-[7px] font-mono text-[11px] font-semibold text-black bg-white rounded-[6px] whitespace-nowrap">
              {v.plate}
            </span>
            {vehicleType === "car" && v.speedClass && (
              <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-bold text-white/90 border border-white/[0.22] rounded-[6px] whitespace-nowrap bg-white/[0.06]">
                {v.speedClassLabel || v.speedClass}
              </span>
            )}
            {v.financed && (
              <span className="inline-flex items-center h-[21px] gap-[5px] text-[12px] font-medium text-white/55 whitespace-nowrap">
                <span className="w-[5px] h-[5px] rounded-full bg-white/55 inline-block" />
                {t("vehicleFinanced")}
              </span>
            )}
            {v.sharedAccess && (
              <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-medium text-white/45 border border-white/[0.14] rounded-[6px] whitespace-nowrap">
                {t("sharedVehicle")}
              </span>
            )}
            {needsService && (
              <span className="inline-flex items-center h-[21px] px-[7px] text-[11px] font-medium text-white/45 border border-white/[0.14] rounded-[6px] whitespace-nowrap">
                {t("vehicleNeedsService")}
              </span>
            )}
          </div>
        </div>

        <div className="flex items-center gap-3 flex-shrink-0">
          {here && (
            <span className="inline-flex items-center h-[22px] px-[10px] text-[11.5px] font-semibold text-accent-text bg-accent rounded-[6px] whitespace-nowrap">
              {garageLabel}
            </span>
          )}
          {(elsewhere || out) && (
            <span className="text-[12px] font-medium text-white/50 whitespace-nowrap">
              {out ? t("vehicleNotInGarage") : v.location}
            </span>
          )}
          {impounded && (
            <span className="inline-flex items-center h-[22px] px-[10px] text-[11.5px] font-semibold text-white border border-white/[0.35] rounded-[6px] whitespace-nowrap bg-white/[0.06]">
              {t("impound")}
            </span>
          )}
          <motion.span
            className="text-white/45 inline-flex"
            animate={{ rotate: expanded ? 180 : 0 }}
            transition={{ duration: 0.18 }}
          >
            <Icon name="chevron-down" className="w-3 h-3" />
          </motion.span>
        </div>
      </div>

      {/* Expanded */}
      <AnimatePresence initial={false}>
        {expanded && (
          <motion.div
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: "auto", opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.18, ease: "easeOut" }}
            className="overflow-hidden"
          >
            <div className="bg-white/[0.02] border-t border-white/[0.05] divide-y divide-white/[0.05]">
              <VehicleStatsPanel
                className="[&>*:first-child]:pl-5 [&>*:last-child]:pr-5"
                fuel={v.fuel}
                engine={v.engine}
                body={v.body}
                labels={{ fuel: t("fuel"), engine: t("engine"), body: t("body"), low: t("statLow") }}
              />

              {features?.mileage && (
                <DetailRow label={t("mileage")} mono>
                  {Math.round(v.mileage || 0)} km
                </DetailRow>
              )}

              {features?.vehicleMods && (v.performanceMods || []).map((mod) => (
                <DetailRow key={mod.id} label={mod.label}>
                  {mod.value}
                </DetailRow>
              ))}

              {vehicleType === "car" && v.speedClass && (
                <DetailRow label={t("vehicleClass")}>{v.speedClassLabel || v.speedClass}</DetailRow>
              )}

              {impounded && (
                <div className="flex flex-col gap-3 px-5 py-3.5">
                  <span className="text-[12.5px] font-semibold text-white/75">{t("impoundInformation")}</span>

                  <div className="flex flex-col gap-[7px] text-[12.5px]">
                    <div className="flex items-start justify-between gap-4">
                      <span className="text-white/45 flex-shrink-0">{t("impoundedReason")}</span>
                      <span className="font-medium text-white/70 text-right">{imp.reason || t("impoundNoReason")}</span>
                    </div>
                    {imp.by && (
                      <div className="flex items-center justify-between gap-4">
                        <span className="text-white/45 flex-shrink-0">{t("impoundedBy")}</span>
                        <span className="font-medium text-white/70">{imp.by}</span>
                      </div>
                    )}
                    {imp.fee > 0 && (
                      <div className="flex items-center justify-between gap-4">
                        <span className="text-white/45 flex-shrink-0">{t("impoundCost")}</span>
                        <span className="font-mono font-medium text-white/80">{fmt.money(imp.fee)}</span>
                      </div>
                    )}
                    <div className="flex items-center justify-between gap-4">
                      <span className="text-white/45 flex-shrink-0">{t("impoundAvailable")}</span>
                      <span className={`font-medium ${(imp.availableAt || 0) > now ? "font-mono text-white/70" : "text-white/80"}`}>
                        {(imp.availableAt || 0) > now ? fmt.dateTime(imp.availableAt) : t("impoundAvailableImmediately")}
                      </span>
                    </div>
                  </div>

                  {impoundLocked && !imp.retrievable ? (
                    <div className="px-3 py-2 rounded-[9px] bg-white/[0.03] border border-white/[0.08] text-[12px] leading-relaxed text-white/50">
                      {t("impoundCollectionContact", imp.by || t("impound"))}
                    </div>
                  ) : !impoundLocked ? (
                    <div className="px-3 py-2 rounded-[9px] bg-accent/[0.08] border border-accent/[0.22] text-[12px] leading-relaxed text-white/70">
                      {t("impoundPlayerCanCollect")}
                    </div>
                  ) : null}
                </div>
              )}

              {financeBlocked && here && (
                <div className="px-5 py-[10px] text-[12px] text-white/50">{t("vehicleFinancedBlocked")}</div>
              )}

              <div className="flex flex-wrap items-center gap-2 px-5 py-3.5">
                {primaryLabel && (
                  <PrimaryButton small onClick={primaryAction}>
                    {primaryLabel}
                  </PrimaryButton>
                )}
                {out && features?.track && (
                  <OutlineButton small onClick={onTrack}>
                    {t("track")}
                  </OutlineButton>
                )}
                {v.canRepair && features?.repair && (
                  <OutlineButton small onClick={onRepair}>
                    {t("repairVehicle")} · {fmt.money(v.repairCost)}
                  </OutlineButton>
                )}
                {secondaryActions.length > 0 && (
                  <ActionGroup className="h-9 ml-auto">
                    {secondaryActions.map((a) => (
                      <GroupButton key={a.key} onClick={a.onClick}>
                        {a.label}
                      </GroupButton>
                    ))}
                  </ActionGroup>
                )}
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  )
}

export function RenameModal({ vehicle, t, onClose, onSaved }) {
  const [nickname, setNickname] = useState("")
  const [busy, setBusy] = useState(false)

  React.useEffect(() => {
    if (vehicle) setNickname(vehicle.nickname || "")
  }, [vehicle])

  const save = async () => {
    if (!vehicle || busy) return
    setBusy(true)
    const resp = await fetchNui(
      "nex:renameVehicle",
      { plate: vehicle.plate, nickname: nickname.trim() },
      {
        ok: true,
        name: nickname.trim() || vehicle.defaultName || vehicle.name,
        nickname: nickname.trim() || null,
        defaultName: vehicle.defaultName,
        notice: t("vehicleRenamedSuccess"),
      }
    )
    setBusy(false)
    if (resp.ok) {
      onSaved(vehicle.plate, {
        name: resp.name,
        nickname: resp.nickname || null,
        defaultName: resp.defaultName || vehicle.defaultName,
      }, resp.notice)
    } else if (resp.notice) {
      onSaved(null, null, resp.notice)
    }
  }

  return (
    <Modal
      open={!!vehicle}
      onClose={onClose}
      title={t("renameVehicle")}
      footer={
        <>
          <PrimaryButton onClick={save} className={busy ? "opacity-40 pointer-events-none" : ""}>
            {t("save")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      {vehicle && (
        <>
          <Field label={t("vehiclePlate")}>
            <div className="h-10 flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[10px] font-mono text-[13px] font-semibold text-white/85">
              {vehicle.plate}
            </div>
          </Field>

          <Field label={t("vehicleNickname")}>
            <TextInput
              value={nickname}
              onChange={setNickname}
              placeholder={vehicle.defaultName || vehicle.name}
              onKeyDown={(e) => e.key === "Enter" && save()}
            />
          </Field>

          <div className="text-[12px] text-white/45 leading-relaxed">{t("renameVehicleHint")}</div>
        </>
      )}
    </Modal>
  )
}

export function TransferModal({ vehicle, garageId, onClose, onDone, t, fmt, transfers }) {
  const [tab, setTab] = useState("garage")
  const [options, setOptions] = useState(null)
  const [target, setTarget] = useState("")
  const [busy, setBusy] = useState(false)

  const bothEnabled = transfers?.betweenGarages && transfers?.betweenPlayers

  React.useEffect(() => {
    if (!vehicle) {
      setOptions(null)
      setTarget("")
      setTab(transfers?.betweenGarages ? "garage" : "player")
      return
    }
    fetchNui("nex:getTransferOptions", { plate: vehicle.plate }, mockTransferOptions).then((opts) => {
      setOptions(opts)
      if (vehicle.state === "elsewhere" && garageId) {
        const canSendHere = (opts?.garages || []).some((g) => g.id === garageId && !g.current)
        if (canSendHere) setTarget(garageId)
      }
    })
  }, [vehicle, garageId, transfers?.betweenGarages])

  const confirm = async () => {
    if (!target || busy) return
    setBusy(true)
    const cb = tab === "garage" ? "nex:transferGarage" : "nex:transferPlayer"
    const body =
      tab === "garage" ? { plate: vehicle.plate, toGarageId: target } : { plate: vehicle.plate, targetId: Number(target) }
    const resp = await fetchNui(cb, body, { ok: true, notice: t("vehicleTransferSuccessGeneral") })
    setBusy(false)
    if (resp.ok) {
      onDone(
        vehicle.plate,
        resp.notice,
        tab === "garage" ? { type: "garage", toGarageId: target } : { type: "player" }
      )
    } else if (resp.notice) {
      onDone(null, resp.notice)
    }
  }

  const garages = (options?.garages || []).filter((g) => !g.current)
  const players = options?.players || []

  return (
    <Modal
      open={!!vehicle}
      onClose={onClose}
      title={bothEnabled ? t("transferToGarageOrPlayer") : tab === "garage" ? t("transferToGarage") : t("transferToPlayer")}
      footer={
        <>
          <PrimaryButton onClick={confirm} className={!target || busy ? "opacity-40 pointer-events-none" : ""}>
            {t("vehicleTransfer")}
            {transfers?.cost > 0 && tab === "garage" ? ` · ${fmt.money(transfers.cost)}` : ""}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      {vehicle && (
        <>
          <div className="flex flex-col gap-[7px]">
            <span className="text-[12.5px] font-medium text-white/65">{t("vehiclePlate")}</span>
            <div className="h-10 flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[10px] font-mono text-[13px] font-semibold text-white/85">
              {vehicle.plate}
            </div>
          </div>

          {bothEnabled && (
            <div className="flex gap-1 p-1 bg-white/[0.04] border border-white/[0.08] rounded-[10px]">
              {["garage", "player"].map((k) => (
                <div
                  key={k}
                  onClick={() => {
                    setTab(k)
                    setTarget("")
                  }}
                  className={`flex-1 h-8 flex items-center justify-center rounded-[7px] text-[12.5px] font-medium cursor-pointer transition-colors ${
                    tab === k ? "bg-accent text-accent-text font-semibold" : "text-white/60 hover:text-white"
                  }`}
                >
                  {k === "garage" ? t("garage") : t("player")}
                </div>
              ))}
            </div>
          )}

          {tab === "garage" ? (
            garages.length ? (
              <Select value={target} onChange={setTarget}>
                <option value="">{t("selectPlaceholder")}</option>
                {garages.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.label}
                  </option>
                ))}
              </Select>
            ) : (
              <div className="text-[12.5px] text-white/45 text-center py-2">{t("noAvailableGarages")}</div>
            )
          ) : players.length ? (
            <Select value={target} onChange={setTarget}>
              <option value="">{t("selectPlaceholder")}</option>
              {players.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name ? `${p.name} (${p.id})` : `ID ${p.id}`}
                </option>
              ))}
            </Select>
          ) : (
            <div className="text-[12.5px] text-white/45 text-center py-2">{t("noPlayersOnline")}</div>
          )}
        </>
      )}
    </Modal>
  )
}

/** Avatar circle with initials and an online/offline presence dot. */
function ShareAvatar({ name, online }) {
  return (
    <div className="relative flex-shrink-0">
      <div className="w-9 h-9 rounded-full bg-white/[0.06] border border-white/[0.10] flex items-center justify-center text-[11px] font-bold text-white/60">
        {initials(name)}
      </div>
      {online != null && (
        <span
          className={`absolute -bottom-px -right-px w-[10px] h-[10px] rounded-full border-2 border-modal ${
            online ? "bg-emerald-400" : "bg-white/25"
          }`}
        />
      )}
    </div>
  )
}

/** Bordered list section with a header row and count badge. */
function ShareSection({ title, count, children }) {
  return (
    <div className="border border-white/[0.08] rounded-[12px] overflow-hidden">
      <div className="flex items-center justify-between gap-3 px-4 py-2.5 bg-white/[0.03] border-b border-white/[0.06]">
        <span className="text-[11px] font-bold uppercase tracking-wider text-white/50">{title}</span>
        <span className="inline-flex items-center justify-center min-w-[22px] h-[18px] px-1.5 rounded-[6px] bg-white/[0.07] font-mono text-[10.5px] font-semibold text-white/60">
          {count}
        </span>
      </div>
      <div className="divide-y divide-white/[0.05] max-h-[230px] overflow-y-auto">{children}</div>
    </div>
  )
}

export function ShareModal({ vehicle, onClose, onDone, t }) {
  const [options, setOptions] = useState(null)
  const [busy, setBusy] = useState(false)

  const refreshOptions = React.useCallback(() => {
    if (!vehicle) {
      setOptions(null)
      return
    }
    fetchNui("nex:getShareOptions", { plate: vehicle.plate }, mockShareOptions).then(setOptions)
  }, [vehicle])

  React.useEffect(() => {
    refreshOptions()
  }, [refreshOptions])

  const toggleShare = async (identifier, add) => {
    if (!vehicle || busy) return
    if (add && options?.canAdd === false) {
      if (options?.impounded && onDone) onDone(t("vehicleShareImpounded"))
      return
    }
    setBusy(true)
    const resp = await fetchNui(
      "nex:updateVehicleShare",
      { plate: vehicle.plate, identifier, add },
      {
        ok: true,
        shared: add
          ? [...(options?.shared || []), identifier]
          : (options?.shared || []).filter((id) => id !== identifier),
      }
    )
    setBusy(false)
    if (resp.ok) {
      // Re-fetch so sharedPlayers / nearby lists stay in sync after revoke
      refreshOptions()
    } else if (resp.notice) {
      onDone(resp.notice)
    }
  }

  const players = options?.players || []
  const sharedPlayers = options?.sharedPlayers || []
  const shared = new Set(options?.shared || [])
  const canAdd = options?.canAdd !== false
  const maxShares = Math.max(0, Number(options?.maxShares) || 0)
  const slotsFull = maxShares > 0 && sharedPlayers.length >= maxShares
  // Nearby players who are not already shared (shared people appear in the section above)
  const nearbyToAdd = canAdd
    ? players.filter((p) => p.identifier && !shared.has(p.identifier))
    : []

  return (
    <Modal
      open={!!vehicle}
      onClose={onClose}
      title={t("shareVehicle")}
      width={440}
      footer={
        <OutlineButton muted onClick={onClose}>
          {t("cancel")}
        </OutlineButton>
      }
    >
      {vehicle && (
        <div className="flex flex-col gap-4">
          {/* Vehicle identity */}
          <div className="flex items-center justify-between gap-3 px-4 py-3 bg-white/[0.03] border border-white/[0.08] rounded-[12px]">
            <span className="text-[13.5px] font-semibold truncate min-w-0">{vehicle.name}</span>
            <span className="inline-flex items-center h-[21px] px-[7px] font-mono text-[11px] font-semibold text-black bg-white rounded-[6px] whitespace-nowrap flex-shrink-0">
              {vehicle.plate}
            </span>
          </div>

          {/* Access slots meter */}
          {maxShares > 0 && (
            <div className="flex flex-col gap-2">
              <div className="flex items-center justify-between text-[11px] font-bold uppercase tracking-wider text-white/45">
                <span>{t("shareAccessSlots")}</span>
                <span className={`font-mono tabular-nums ${slotsFull ? "text-white/80" : ""}`}>
                  {sharedPlayers.length} / {maxShares}
                </span>
              </div>
              <div className="flex gap-1">
                {Array.from({ length: maxShares }, (_, i) => (
                  <div
                    key={i}
                    className={`h-[5px] flex-1 rounded-full ${
                      i < sharedPlayers.length ? "bg-accent" : "bg-white/[0.10]"
                    }`}
                  />
                ))}
              </div>
            </div>
          )}

          {options?.impounded && (
            <div className="text-[12px] font-medium text-amber-200/90 border border-amber-400/25 bg-amber-500/10 rounded-md px-3 py-2">
              {t("vehicleShareImpounded")}
            </div>
          )}

          <ShareSection title={t("currentlyShared")} count={sharedPlayers.length}>
            {sharedPlayers.length === 0 ? (
              <div className="text-[12.5px] text-white/40 text-center px-4 py-5">{t("noSharedPlayers")}</div>
            ) : (
              sharedPlayers.map((p) => (
                <div key={p.identifier} className="flex items-center gap-3 px-4 py-2.5">
                  <ShareAvatar name={p.name || p.identifier} online={p.online} />
                  <div className="flex flex-col gap-0.5 flex-1 min-w-0">
                    <span className="text-[13px] font-medium truncate">{p.name || p.identifier}</span>
                    <span className="text-[11px] text-white/40">
                      {p.online ? t("online") : t("offline")}
                      {p.online && p.nearby && <span className="text-white/30"> · {t("shareNearby")}</span>}
                    </span>
                  </div>
                  <OutlineButton
                    small
                    muted
                    onClick={() => toggleShare(p.identifier, false)}
                    className={busy ? "opacity-40 pointer-events-none" : ""}
                  >
                    {t("removeShare")}
                  </OutlineButton>
                </div>
              ))
            )}
          </ShareSection>

          {canAdd && (
            <ShareSection title={t("shareNearbyPlayers")} count={nearbyToAdd.length}>
              {nearbyToAdd.length === 0 ? (
                <div className="text-[12.5px] text-white/40 text-center px-4 py-5">{t("noPlayersOnline")}</div>
              ) : (
                nearbyToAdd.map((p) => (
                  <div key={p.id || p.identifier} className="flex items-center gap-3 px-4 py-2.5">
                    <ShareAvatar name={p.name || `ID ${p.id}`} />
                    <div className="flex flex-col gap-0.5 flex-1 min-w-0">
                      <span className="text-[13px] font-medium truncate">{p.name || `ID ${p.id}`}</span>
                      <span className="font-mono text-[11px] text-white/40">ID {p.id}</span>
                    </div>
                    <OutlineButton
                      small
                      onClick={() => toggleShare(p.identifier, true)}
                      className={busy || slotsFull ? "opacity-40 pointer-events-none" : ""}
                    >
                      <Icon name="plus" className="w-3.5 h-3.5" />
                      {t("addShare")}
                    </OutlineButton>
                  </div>
                ))
              )}
            </ShareSection>
          )}

          <div className="text-[12px] text-white/45 leading-relaxed">{t("shareAccessHint")}</div>
        </div>
      )}
    </Modal>
  )
}

export function SellModal({ vehicle, onClose, onDone, t, fmt }) {
  const [targetId, setTargetId] = useState("")
  const [price, setPrice] = useState("")
  const [players, setPlayers] = useState([])
  const [busy, setBusy] = useState(false)

  React.useEffect(() => {
    if (!vehicle) {
      setTargetId("")
      setPrice("")
      return
    }
    fetchNui("nex:getShareOptions", { plate: vehicle.plate }, { players: [] }).then((opts) => setPlayers(opts.players || []))
  }, [vehicle])

  const confirm = async () => {
    if (!vehicle || busy || !targetId || !price) return
    setBusy(true)
    const resp = await fetchNui(
      "nex:sellVehicle",
      { plate: vehicle.plate, targetId: Number(targetId), price: Number(price) },
      { ok: true, pending: true, notice: t("vehicleSellOfferSent") }
    )
    setBusy(false)
    // A pending response means the buyer still has to accept the offer —
    // keep the vehicle in the list until the sale actually completes
    if (resp.ok) onDone(resp.pending ? null : vehicle.plate, resp.notice)
    else if (resp.notice) onDone(null, resp.notice)
  }

  return (
    <Modal
      open={!!vehicle}
      onClose={onClose}
      title={t("sellVehicle")}
      footer={
        <>
          <PrimaryButton onClick={confirm} className={!targetId || !price || busy ? "opacity-40 pointer-events-none" : ""}>
            {t("sellVehicle")}
          </PrimaryButton>
          <OutlineButton muted onClick={onClose}>
            {t("cancel")}
          </OutlineButton>
        </>
      }
    >
      {vehicle && (
        <>
          <Field label={t("vehiclePlate")}>
            <div className="h-10 flex items-center px-[14px] bg-white/5 border border-white/10 rounded-[10px] font-mono text-[13px] font-semibold text-white/85">
              {vehicle.plate}
            </div>
          </Field>
          <Field label={t("player")}>
            <Select value={targetId} onChange={setTargetId}>
              <option value="">{t("selectPlaceholder")}</option>
              {players.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.name ? `${p.name} (${p.id})` : `ID ${p.id}`}
                </option>
              ))}
            </Select>
          </Field>
          <Field label={t("sellPrice")}>
            <TextInput value={price} onChange={setPrice} placeholder="0" />
          </Field>
        </>
      )}
    </Modal>
  )
}
