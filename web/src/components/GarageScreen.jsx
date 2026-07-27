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
  SpecGrid,
  Modal,
  Select,
  EmptyState,
  Field,
  TextInput,
  Readout,
} from "./ui"
import { Icon } from "./icons"
import { mockTransferOptions, mockShareOptions } from "../lib/mock"

const PER_PAGE = 50
const STATE_FILTERS = ["all", "here", "out", "elsewhere"]

/** Dim separator between footer metadata groups. */
const Dot = () => (
  <span aria-hidden className="text-ox-dim flex-shrink-0">
    ·
  </span>
)

/** Factor a shared trailing word out of the class labels so the footer reads
    "D, C, B, A, S Class" rather than "D Class, C Class, B Class, …". Labels are
    config-driven and localized, so this only collapses when every one of them
    genuinely ends in the same word — otherwise the raw list is returned. */
function compactClassList(labels) {
  const list = (labels || []).map((l) => String(l).trim()).filter(Boolean)
  if (list.length < 2) return list.join(", ")

  const parts = list.map((l) => l.split(/\s+/))
  const tail = parts[0][parts[0].length - 1]
  const shared = parts.every((p) => p.length > 1 && p[p.length - 1] === tail)
  if (!shared) return list.join(", ")

  return `${parts.map((p) => p.slice(0, -1).join(" ")).join(", ")} ${tail}`
}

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
    const resp = await fetchNui("nexdev_garages:nui:take-out", { plate: v.plate }, { ok: true })
    setBusy(false)
    if (resp.ok) {
      removeVehicle(v.plate)
    } else if (resp.notice) {
      flash(resp.notice)
    }
  }

  const track = async (v) => {
    await fetchNui("nexdev_garages:nui:track", { plate: v.plate }, { ok: true })
  }

  const togglePin = async (v) => {
    const resp = await fetchNui("nexdev_garages:nui:pin-vehicle", { plate: v.plate, pinned: !v.pinned }, { ok: true, pinned: !v.pinned })
    if (resp.ok) updateVehicle(v.plate, { pinned: resp.pinned })
  }

  const repair = async (v) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui("nexdev_garages:nui:repair-vehicle", { plate: v.plate }, { ok: true, engine: 100, body: 100, repairCost: 0, needsService: false })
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
    await fetchNui("nexdev_garages:nui:go-inside", {}, { ok: true })
  }

  const returnToOwner = async (v) => {
    if (busy) return
    setBusy(true)
    const resp = await fetchNui("nexdev_garages:nui:impound-return-to-owner", { plate: v.plate }, { ok: true })
    setBusy(false)
    if (resp.ok) removeVehicle(v.plate)
    else if (resp.notice) flash(resp.notice)
  }

  return (
    <Panel
      icon={<Icon name={isImpound ? "warning" : "garage"} className="w-[18px] h-[18px]" />}
      title={garageLabel || garageId}
      subtitle={isImpound ? t("impound") : undefined}
      onClose={onClose}
      closeLabel={t("close")}
      /* Parking fee and accepted classes live here rather than in their own
         strip under the toolbar: they are static reference text, they belong
         with the other counts, and dropping the strip returns a full row to
         the vehicle list. */
      footerLeft={
        <>
          <span className="whitespace-nowrap flex-shrink-0">
            {filtered.length} {t("vehicles")}
            {capacity?.max > 0 ? ` · ${capacity.used}/${capacity.max}` : ""}
          </span>

          {showStoreFee && (
            <>
              <Dot />
              <span className="whitespace-nowrap flex-shrink-0">
                {t("garageStoreFee")} <span className="text-ox-subtle">{fmt.money(capacity.storeFee)}</span>
              </span>
            </>
          )}

          {showClassInfo && (
            <>
              <Dot />
              <span
                className="truncate text-ox-subtle"
                title={`${t("vehicleClasses")}: ${(garageVehicleClassLabels || garageVehicleClasses).join(", ")}`}
              >
                {compactClassList(garageVehicleClassLabels || garageVehicleClasses)}
              </span>
            </>
          )}
        </>
      }
    >
      {/* Filter strip — search + state filter on their own layer so the two
          controls read as one toolbar rather than floating in the list. */}
      <div className="shrink-0 flex items-center gap-2.5 px-5 py-3.5 bg-ox-surface border-b border-ox-border">
        <div className="relative flex-1 min-w-0">
          <input
            value={search}
            onChange={(e) => {
              setSearch(e.target.value)
              setPage(0)
            }}
            placeholder={t("search")}
            className="ox-input-slim !pl-9"
          />
          <Icon
            name="search"
            className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none text-ox-dim"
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
          <PrimaryButton size="toolbar" onClick={goInside} className="flex-shrink-0">
            <Icon name="arrow-enter" className="w-4 h-4" />
            <span>{t("goInside")}</span>
          </PrimaryButton>
        )}
      </div>

      {/* Vehicle list */}
      <div className="ox-body ox-stack flex-1 min-h-0 overflow-y-auto px-4 py-3.5 gap-2.5">
        {pageItems.map((v, i) => (
          <VehicleRow
            key={v.plate}
            v={v}
            index={i}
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
          <div className="flex items-center justify-center gap-2.5 pt-1.5 pb-0.5">
            <button
              type="button"
              onClick={() => setPage(Math.max(0, page - 1))}
              disabled={page === 0}
              className="ox-btn-mini"
            >
              <Icon name="chevron-down" className="w-3 h-3 rotate-90" />
              {t("previous")}
            </button>
            <span className="font-mono text-[12px] font-semibold text-ox-muted tabular-nums px-1">
              {t("page")} {page + 1} {t("of")} {pages}
            </span>
            <button
              type="button"
              onClick={() => setPage(Math.min(pages - 1, page + 1))}
              disabled={page >= pages - 1}
              className="ox-btn-mini"
            >
              {t("next")}
              <Icon name="chevron-down" className="w-3 h-3 -rotate-90" />
            </button>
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

/** Capped entrance stagger — beyond ~12 rows the delay stops growing so a
    50-item page never takes a second and a half to finish appearing. */
const staggerDelay = (i) => `${Math.min(i, 12) * 22}ms`

function VehicleRow({
  v,
  index,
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
    <div
      className={`ox-card animate-rise overflow-hidden ${expanded ? "is-active" : ""}`}
      style={{ animationDelay: staggerDelay(index) }}
    >
      {/* Summary row — thumbnail, identity, state, chevron. Pinned is carried by
          the star on the thumbnail and expanded by the card's own active skin,
          so the row needs no left marker. */}
      <div onClick={onToggle} className="grid grid-cols-[auto_minmax(0,1fr)_auto] items-stretch cursor-pointer">
        <div className="flex items-center pl-4 py-3">
          <div className="w-[86px] h-[50px] rounded-[7px] border border-ox-border-light thumb-stripes flex items-center justify-center flex-shrink-0 text-[19px] font-bold text-ox-dim overflow-hidden relative">
            {v.pinned && (
              <span className="absolute top-1 left-1 z-[1] text-accent-text bg-accent rounded-[4px] p-[3px] leading-none">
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
        </div>

        <div className="flex flex-col gap-[7px] min-w-0 px-3.5 py-3 justify-center">
          <div className="text-[14.5px] font-bold text-ox-bright truncate leading-[1.2]">{v.name}</div>
          <div className="flex items-center gap-1.5 flex-wrap">
            <span className="ox-plate">{v.plate}</span>
            {vehicleType === "car" && v.speedClass && (
              <span className="inline-flex items-center h-[22px] px-[7px] text-[11px] font-bold text-ox-subtle border border-ox-border-light rounded-[6px] bg-ox-elevated whitespace-nowrap">
                {v.speedClassLabel || v.speedClass}
              </span>
            )}
            {v.financed && (
              <span className="inline-flex items-center h-[22px] gap-[5px] text-[11.5px] font-medium text-ox-muted whitespace-nowrap">
                <span className="w-[5px] h-[5px] rounded-full bg-ox-muted inline-block" />
                {t("vehicleFinanced")}
              </span>
            )}
            {v.sharedAccess && (
              <span className="inline-flex items-center h-[22px] px-[7px] text-[11px] font-medium text-ox-muted border border-ox-border rounded-[6px] whitespace-nowrap">
                {t("sharedVehicle")}
              </span>
            )}
            {needsService && (
              <span className="ox-pill ox-pill-warn !h-[22px] !py-0">{t("vehicleNeedsService")}</span>
            )}
          </div>
        </div>

        <div className="flex items-center gap-3 flex-shrink-0 pr-4 py-3">
          {here && <span className="ox-chip-bright max-w-[150px] truncate">{garageLabel}</span>}
          {(elsewhere || out) && (
            <span className="text-[12px] font-semibold text-ox-muted whitespace-nowrap">
              {out ? t("vehicleNotInGarage") : v.location}
            </span>
          )}
          {impounded && <span className="ox-pill ox-pill-danger">{t("impound")}</span>}
          <motion.span
            className="text-ox-dim inline-flex"
            animate={{ rotate: expanded ? 180 : 0 }}
            transition={{ duration: 0.18 }}
          >
            <Icon name="chevron-down" className="w-3 h-3" />
          </motion.span>
        </div>
      </div>

      {/* Expanded detail — steps down to the chrome surface so it reads as
          recessed inside the card rather than as a second card. */}
      <AnimatePresence initial={false}>
        {expanded && (
          <motion.div
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: "auto", opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.18, ease: "easeOut" }}
            className="overflow-hidden"
          >
            <div className="bg-ox-bg border-t border-ox-border divide-y divide-ox-border">
              <VehicleStatsPanel
                fuel={v.fuel}
                engine={v.engine}
                body={v.body}
                labels={{ fuel: t("fuel"), engine: t("engine"), body: t("body"), low: t("statLow") }}
              />

              {/* Mileage, class and every performance mod share one 3-up grid
                  so the spec sheet stays three rows instead of seven bands. */}
              <SpecGrid
                items={[
                  features?.mileage && {
                    key: "mileage",
                    label: t("mileage"),
                    value: `${Math.round(v.mileage || 0)} km`,
                    mono: true,
                  },
                  vehicleType === "car" &&
                    v.speedClass && {
                      key: "class",
                      label: t("vehicleClass"),
                      value: v.speedClassLabel || v.speedClass,
                    },
                  ...(features?.vehicleMods
                    ? (v.performanceMods || []).map((mod) => ({
                        key: mod.id,
                        label: mod.label,
                        value: mod.value,
                      }))
                    : []),
                ]}
              />

              {impounded && (
                <div className="flex flex-col gap-3 px-5 py-4">
                  <span className="text-[12.5px] font-bold text-ox-subtle">{t("impoundInformation")}</span>

                  <div className="flex flex-col gap-2 text-[12.5px]">
                    <div className="flex items-start justify-between gap-4">
                      <span className="text-ox-muted flex-shrink-0">{t("impoundedReason")}</span>
                      <span className="font-semibold text-ox-subtle text-right">{imp.reason || t("impoundNoReason")}</span>
                    </div>
                    {imp.by && (
                      <div className="flex items-center justify-between gap-4">
                        <span className="text-ox-muted flex-shrink-0">{t("impoundedBy")}</span>
                        <span className="font-semibold text-ox-subtle">{imp.by}</span>
                      </div>
                    )}
                    {imp.fee > 0 && (
                      <div className="flex items-center justify-between gap-4">
                        <span className="text-ox-muted flex-shrink-0">{t("impoundCost")}</span>
                        <span className="font-mono font-bold text-ox-subtle tabular-nums">{fmt.money(imp.fee)}</span>
                      </div>
                    )}
                    <div className="flex items-center justify-between gap-4">
                      <span className="text-ox-muted flex-shrink-0">{t("impoundAvailable")}</span>
                      <span
                        className={`font-semibold text-ox-subtle ${(imp.availableAt || 0) > now ? "font-mono tabular-nums" : ""}`}
                      >
                        {(imp.availableAt || 0) > now ? fmt.dateTime(imp.availableAt) : t("impoundAvailableImmediately")}
                      </span>
                    </div>
                  </div>

                  {impoundLocked && !imp.retrievable ? (
                    <div className="ox-note">{t("impoundCollectionContact", imp.by || t("impound"))}</div>
                  ) : !impoundLocked ? (
                    <div className="ox-note-success">{t("impoundPlayerCanCollect")}</div>
                  ) : null}
                </div>
              )}

              {financeBlocked && here && (
                <div className="px-5 py-3">
                  <div className="ox-note-warn">{t("vehicleFinancedBlocked")}</div>
                </div>
              )}

              <div className="flex flex-wrap items-center gap-2 px-4 py-3.5">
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
      "nexdev_garages:nui:rename-vehicle",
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
      icon="pencil"
      title={t("renameVehicle")}
      footer={
        <>
          <PrimaryButton onClick={save} disabled={busy}>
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
            <Readout mono>{vehicle.plate}</Readout>
          </Field>

          <Field label={t("vehicleNickname")} hint={t("renameVehicleHint")}>
            <TextInput
              value={nickname}
              onChange={setNickname}
              placeholder={vehicle.defaultName || vehicle.name}
              onKeyDown={(e) => e.key === "Enter" && save()}
            />
          </Field>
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
    fetchNui("nexdev_garages:nui:get-transfer-options", { plate: vehicle.plate }, mockTransferOptions).then((opts) => {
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
    const cb = tab === "garage" ? "nexdev_garages:nui:transfer-garage" : "nexdev_garages:nui:transfer-player"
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
      icon="swap"
      title={bothEnabled ? t("transferToGarageOrPlayer") : tab === "garage" ? t("transferToGarage") : t("transferToPlayer")}
      footer={
        <>
          <PrimaryButton onClick={confirm} disabled={!target || busy}>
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
          <Field label={t("vehiclePlate")}>
            <Readout mono>{vehicle.plate}</Readout>
          </Field>

          {bothEnabled && (
            <div className="ox-seg w-full">
              {["garage", "player"].map((k) => (
                <button
                  key={k}
                  type="button"
                  onClick={() => {
                    setTab(k)
                    setTarget("")
                  }}
                  className={`ox-seg-btn flex-1 ${tab === k ? "is-active" : ""}`}
                >
                  {k === "garage" ? t("garage") : t("player")}
                </button>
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
              <div className="ox-note justify-center">{t("noAvailableGarages")}</div>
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
            <div className="ox-note justify-center">{t("noPlayersOnline")}</div>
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
      <div className="w-9 h-9 rounded-full bg-ox-elevated border border-ox-border-light flex items-center justify-center text-[11px] font-bold text-ox-muted">
        {initials(name)}
      </div>
      {online != null && (
        <span
          className={`absolute -bottom-px -right-px w-[10px] h-[10px] rounded-full border-2 border-ox-card ${
            online ? "bg-emerald-400" : "bg-ox-border-bright"
          }`}
        />
      )}
    </div>
  )
}

/** Bordered list section with a header row and count badge. */
function ShareSection({ title, count, children }) {
  return (
    <div className="rounded-[9px] border border-ox-border overflow-hidden">
      <div className="flex items-center justify-between gap-3 px-4 py-2.5 bg-ox-bg border-b border-ox-border">
        <span className="text-[12.5px] font-semibold text-ox-subtle">{title}</span>
        <span className="inline-flex items-center justify-center min-w-[22px] h-[18px] px-1.5 rounded-[6px] bg-ox-card border border-ox-border-light font-mono text-[10.5px] font-bold text-ox-muted tabular-nums">
          {count}
        </span>
      </div>
      <div className="divide-y divide-ox-border bg-ox-card max-h-[230px] overflow-y-auto">{children}</div>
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
    fetchNui("nexdev_garages:nui:get-share-options", { plate: vehicle.plate }, mockShareOptions).then(setOptions)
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
      "nexdev_garages:nui:update-vehicle-share",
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
      icon="users"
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
          <div className="ox-card-static flex items-center justify-between gap-3 px-4 py-3">
            <span className="text-[13.5px] font-bold text-ox-bright truncate min-w-0">{vehicle.name}</span>
            <span className="ox-plate flex-shrink-0">{vehicle.plate}</span>
          </div>

          {/* Access slots meter */}
          {maxShares > 0 && (
            <div className="flex flex-col gap-2">
              <div className="flex items-center justify-between text-[12.5px] font-medium text-ox-muted">
                <span>{t("shareAccessSlots")}</span>
                <span className={`font-mono tabular-nums ${slotsFull ? "text-accent" : ""}`}>
                  {sharedPlayers.length} / {maxShares}
                </span>
              </div>
              <div className="flex gap-1">
                {Array.from({ length: maxShares }, (_, i) => (
                  <div
                    key={i}
                    className={`h-[5px] flex-1 rounded-full ${i < sharedPlayers.length ? "bg-accent" : "bg-ox-elevated"}`}
                  />
                ))}
              </div>
            </div>
          )}

          {options?.impounded && <div className="ox-note-warn">{t("vehicleShareImpounded")}</div>}

          <ShareSection title={t("currentlyShared")} count={sharedPlayers.length}>
            {sharedPlayers.length === 0 ? (
              <div className="text-[12.5px] font-medium text-ox-dim text-center px-4 py-5">{t("noSharedPlayers")}</div>
            ) : (
              sharedPlayers.map((p) => (
                <div key={p.identifier} className="flex items-center gap-3 px-4 py-2.5">
                  <ShareAvatar name={p.name || p.identifier} online={p.online} />
                  <div className="flex flex-col gap-0.5 flex-1 min-w-0">
                    <span className="text-[13px] font-semibold text-ox-subtle truncate">{p.name || p.identifier}</span>
                    <span className="text-[11px] text-ox-muted">
                      {p.online ? t("online") : t("offline")}
                      {p.online && p.nearby && <span className="text-ox-dim"> · {t("shareNearby")}</span>}
                    </span>
                  </div>
                  <button
                    type="button"
                    onClick={() => toggleShare(p.identifier, false)}
                    disabled={busy}
                    className="ox-btn-mini-danger"
                  >
                    {t("removeShare")}
                  </button>
                </div>
              ))
            )}
          </ShareSection>

          {canAdd && (
            <ShareSection title={t("shareNearbyPlayers")} count={nearbyToAdd.length}>
              {nearbyToAdd.length === 0 ? (
                <div className="text-[12.5px] font-medium text-ox-dim text-center px-4 py-5">{t("noPlayersOnline")}</div>
              ) : (
                nearbyToAdd.map((p) => (
                  <div key={p.id || p.identifier} className="flex items-center gap-3 px-4 py-2.5">
                    <ShareAvatar name={p.name || `ID ${p.id}`} />
                    <div className="flex flex-col gap-0.5 flex-1 min-w-0">
                      <span className="text-[13px] font-semibold text-ox-subtle truncate">{p.name || `ID ${p.id}`}</span>
                      <span className="font-mono text-[11px] text-ox-muted">ID {p.id}</span>
                    </div>
                    <button
                      type="button"
                      onClick={() => toggleShare(p.identifier, true)}
                      disabled={busy || slotsFull}
                      className="ox-btn-mini"
                    >
                      <Icon name="plus" className="w-3.5 h-3.5" />
                      {t("addShare")}
                    </button>
                  </div>
                ))
              )}
            </ShareSection>
          )}

          <div className="ox-hint">{t("shareAccessHint")}</div>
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
    fetchNui("nexdev_garages:nui:get-share-options", { plate: vehicle.plate }, { players: [] }).then((opts) => setPlayers(opts.players || []))
  }, [vehicle])

  const confirm = async () => {
    if (!vehicle || busy || !targetId || !price) return
    setBusy(true)
    const resp = await fetchNui(
      "nexdev_garages:nui:sell-vehicle",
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
      icon="dollar"
      title={t("sellVehicle")}
      footer={
        <>
          <PrimaryButton onClick={confirm} disabled={!targetId || !price || busy}>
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
            <Readout mono>{vehicle.plate}</Readout>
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
            <TextInput value={price} onChange={setPrice} placeholder="0" mono />
          </Field>
        </>
      )}
    </Modal>
  )
}
