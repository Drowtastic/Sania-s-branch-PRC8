/*
    inc_tinyhut

    Shared support functions for Leomund's Tiny Hut.

    By: Sania
    Created: 2026-04-08
    Modified: 2026-04-08

    Tiny Hut
    Evocation [Force]
    Level: Brd 3, Sor/Wiz 3
    Components: V, S, M
    Casting Time: 1 standard action
    Range: 20 ft.
    Effect: 20-ft.-radius sphere centered on your location
    Duration: 2 hours/level (D)
    Saving Throw: None
    Spell Resistance: No

    This include handles instance reservation, outside hut creation,
    entry and exit transport, and collapse cleanup for the Tiny Hut spell.

    <BEGIN NOTES TO SCRIPTER - MAY BE DELETED LATER>
    Modify as necessary.
    Keep shared Tiny Hut behavior here so the spell, use, and dispel
    scripts all rely on the same lifecycle rules.
    <END NOTES TO SCRIPTER>
*/

#include "prc_alterations"
#include "prc_misc_const"
#include "prc_inc_teleport"

// Shared local variable keys used by the outside hut object, inside exit, and occupants.
const string TH_VAR_CASTER        = "TH_CASTER";
const string TH_VAR_CASTER_LEVEL  = "TH_CASTER_LEVEL";
const string TH_VAR_EXIT          = "TH_EXIT";
const string TH_VAR_HUT           = "TH_HUT";
const string TH_VAR_INSTANCE      = "TH_INSTANCE_INDEX";
const string TH_VAR_OUTSIDE       = "TH_OUTSIDE_LOC";
const string TH_VAR_RETURN_AREA   = "TH_RETURN_AREA";
const string TH_VAR_RETURN_TAG    = "TH_RETURN_TAG";
const string TH_VAR_RETURN_VALID  = "TH_RETURN_VALID";
const string TH_VAR_RETURN_OX     = "TH_RETURN_OX";
const string TH_VAR_RETURN_OY     = "TH_RETURN_OY";
const string TH_VAR_RETURN_OZ     = "TH_RETURN_OZ";
const string TH_VAR_RETURN_X      = "TH_RETURN_X";
const string TH_VAR_RETURN_Y      = "TH_RETURN_Y";
const string TH_VAR_RETURN_Z      = "TH_RETURN_Z";
const string TH_VAR_RETURN_F      = "TH_RETURN_F";
const string TH_VAR_COLLAPSING    = "TH_COLLAPSING";
const string TH_VAR_RING_LOCK     = "TH_RING_LOCK";
const string TH_VAR_VFX_AOE       = "TH_VFX_AOE";
const string TH_VAR_VFX_AOE_IN    = "TH_VFX_AOE_IN";

// Module-level state used to cache how many hut instances exist and which one to try next.
const string TH_MODULE_MAX        = "TH_MAXHUT";
const string TH_MODULE_NEXT       = "TH_NEXTHUT";

// Runtime identifiers for the outside hut and the inside exit objects.
const string TH_PLACEABLE_RESREF  = "tinyhut_ext";
const string TH_ENTRANCE_TAG      = "TinyHutEntrance";
const string TH_EXIT_PREFIX       = "TinyHutExit";
const string TH_VFX_AOE_TAG       = "VFX_PER_THUT";
const string TH_VFX_AOE_IN_TAG    = "VFXPTHUTIN";

// Ring sizes are kept in meters because NWScript shape checks operate in metric units.
const float TH_RING_RADIUS        = 6.096f; // 20 feet
const float TH_OUTSIDE_RING_INNER_RADIUS = 4.572f; // 15 feet
const float TH_INSIDE_RING_RADIUS = 7.620f; // 25 feet
const float TH_RING_INNER_RADIUS  = 6.096f; // 20 feet
const float TH_RING_LOCK_TIME     = 3.0f;
const float TH_CAST_RING_LOCK_TIME = 3.0f;
const float TH_EXIT_RING_LOCK_TIME = 0.5f;
const float TH_RING_PULSE_TIME    = 0.25f;
const float TH_EXIT_DELAY_TIME    = 0.0f;
const float TH_ENTRY_OFFSET       = 0.762f; // 2.5 feet inside the inner ring
const float TH_EXIT_OFFSET        = 1.524f; // 5 feet beyond the outer ring
const int   TH_MAX_OCCUPANTS      = 10;     // caster plus up to 9 others

string TinyHutBuildExitTag(int nIndex);
int TinyHutGetMaxInstances();
int TinyHutGetNextInstanceIndex();
object TinyHutGetExitByIndex(int nIndex);
int TinyHutAreaHasPlayers(object oArea);
object TinyHutFindVacantExit();
location TinyHutGetInsideLocation(object oExit);
location TinyHutGetInitialInsideArrivalLocation(object oCreature, object oHut);
location TinyHutGetInsideArrivalLocation(object oCreature, object oHut);
location TinyHutGetOutsideLocation(object oHut);
location TinyHutGetOutsideArrivalLocation(object oCreature, object oHut);
location TinyHutGetSavedReturnLocation(object oCreature, object oHut);
object TinyHutGetLinkedExit(object oHut);
object TinyHutFindVFX(location lLoc, string sTag);
int TinyHutCanReachExit(object oCreature, object oExit, int bInform = FALSE);
int TinyHutCanTransport(object oCreature, object oHut, int bInform = FALSE);
int TinyHutGetOccupantCount(object oHut);
int TinyHutCanEnter(object oCreature, object oHut, int bInform = FALSE);
float TinyHutGetDistanceToLocation(object oCreature, location lTarget);
void TinyHutClearOccupant(object oCreature);
void TinyHutStoreReturnLocation(object oCreature, object oHut);
void TinyHutSetRingLock(object oCreature);
void TinyHutSetRingLockForTime(object oCreature, float fDuration);
int TinyHutHasRingLock(object oCreature);
void TinyHutSendCreatureInside(object oCreature, object oHut);
void TinyHutSendCreatureInsideCentered(object oCreature, object oHut);
void TinyHutSendCreatureOutside(object oCreature, object oHut);
void TinyHutSendCreatureOutsideSaved(object oCreature, object oHut);
void TinyHutHandleCasterExit(object oCaster, object oHut);
void TinyHutHandleCasterRingExit(object oCaster, object oHut);
void TinyHutPulse(object oHut);
void TinyHutCollapse(object oHut);
void TinyHutTransportInitialParty(object oCaster, object oHut, float fRange);
void TinyHutCreateExteriorVFX(object oHut, float fDuration);
void TinyHutCreateInteriorVFX(object oHut, float fDuration);
object TinyHutCreateEntrance(object oCaster, object oExit, location lOutside);
void TinyHutBindExitToEntrance(object oExit, object oEntrance, int nInstance);

string TinyHutBuildExitTag(int nIndex)
{
    // Interior exits follow TinyHutExit01, TinyHutExit02, and so on.
    return TH_EXIT_PREFIX + (nIndex < 10 ? "0" : "") + IntToString(nIndex);
}

int TinyHutGetMaxInstances()
{
    object oModule = GetModule();
    int nMax = GetLocalInt(oModule, TH_MODULE_MAX);
    if (nMax > 0) return nMax;

    // Count how many tagged Tiny Hut exits exist so the script can cycle through them.
    int i = 1;
    while (GetIsObjectValid(GetObjectByTag(TinyHutBuildExitTag(i), 0)))
    {
        i++;
    }

    nMax = i - 1;
    if (nMax > 0)
    {
        SetLocalInt(oModule, TH_MODULE_MAX, nMax);
    }
    return nMax;
}

int TinyHutGetNextInstanceIndex()
{
    object oModule = GetModule();
    int nMax = TinyHutGetMaxInstances();
    if (nMax < 1) return 0;

    // Use round-robin selection so repeated casts do not always favor the first instance.
    int nNext = GetLocalInt(oModule, TH_MODULE_NEXT) + 1;
    if (nNext > nMax) nNext = 1;
    SetLocalInt(oModule, TH_MODULE_NEXT, nNext);
    return nNext;
}

object TinyHutGetExitByIndex(int nIndex)
{
    if (nIndex < 1) return OBJECT_INVALID;
    return GetObjectByTag(TinyHutBuildExitTag(nIndex), 0);
}

int TinyHutAreaHasPlayers(object oArea)
{
    // Treat an instance as busy if any PC is still standing in that area.
    object oPC = GetFirstPC();
    while (GetIsObjectValid(oPC))
    {
        if (GetArea(oPC) == oArea) return TRUE;
        oPC = GetNextPC();
    }
    return FALSE;
}

object TinyHutFindVacantExit()
{
    int nMax = TinyHutGetMaxInstances();
    if (nMax < 1) return OBJECT_INVALID;

    int i;
    for (i = 0; i < nMax; i++)
    {
        int nIndex = TinyHutGetNextInstanceIndex();
        object oExit = TinyHutGetExitByIndex(nIndex);
        if (!GetIsObjectValid(oExit)) continue;

        // Skip exits already bound to an active hut or whose interior still has players inside.
        object oEntrance = GetLocalObject(oExit, TH_VAR_HUT);
        object oArea = GetArea(oExit);
        if (GetIsObjectValid(oEntrance)) continue;
        if (TinyHutAreaHasPlayers(oArea)) continue;

        return oExit;
    }

    return OBJECT_INVALID;
}

location TinyHutGetInsideLocation(object oExit)
{
    // Party members arrive at the interior exit's position and facing.
    object oArea = GetArea(oExit);
    return Location(oArea, GetPosition(oExit), GetFacing(oExit));
}

location TinyHutGetInitialInsideArrivalLocation(object oCreature, object oHut)
{
    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oExit))
    {
        return TinyHutGetInsideLocation(oExit);
    }

    location lInsideCenter = TinyHutGetInsideLocation(oExit);
    location lOutsideCenter = TinyHutGetOutsideLocation(oHut);
    vector vOffset = GetPosition(oCreature) - GetPositionFromLocation(lOutsideCenter);
    vOffset.z = 0.0f;

    float fMagnitude = VectorMagnitude(vOffset);
    float fSafeRadius = TH_RING_INNER_RADIUS - TH_ENTRY_OFFSET;
    if (fMagnitude > fSafeRadius && fMagnitude > 0.01f)
    {
        vOffset = (vOffset / fMagnitude) * fSafeRadius;
    }

    vector vInsideCenter = GetPositionFromLocation(lInsideCenter);
    vector vTarget = vInsideCenter + vOffset;
    return Location(GetAreaFromLocation(lInsideCenter), vTarget, GetFacing(oCreature));
}

location TinyHutGetInsideArrivalLocation(object oCreature, object oHut)
{
    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oExit))
    {
        return TinyHutGetInsideLocation(oExit);
    }

    location lInsideCenter = TinyHutGetInsideLocation(oExit);
    location lOutsideCenter = TinyHutGetOutsideLocation(oHut);
    vector vOutsideCenter = GetPositionFromLocation(lOutsideCenter);
    vector vCreature = GetPosition(oCreature);
    vector vOffset = vCreature - vOutsideCenter;
    vOffset.z = 0.0f;

    float fMagnitude = VectorMagnitude(vOffset);
    float fFacing = GetFacing(oCreature);

    // If the creature is close to the center, use facing so manual entry still preserves direction.
    if (fMagnitude < 0.5f)
    {
        vOffset.x = cos(fFacing);
        vOffset.y = sin(fFacing);
        fMagnitude = VectorMagnitude(vOffset);
    }

    if (fMagnitude < 0.01f)
    {
        return lInsideCenter;
    }

    vector vDir = vOffset / fMagnitude;
    vector vInsideCenter = GetPositionFromLocation(lInsideCenter);
    vector vTarget = vInsideCenter + (vDir * (TH_RING_INNER_RADIUS - TH_ENTRY_OFFSET));
    float fInFacing = VectorToAngle(vDir);

    return Location(GetAreaFromLocation(lInsideCenter), vTarget, fInFacing);
}

location TinyHutGetOutsideLocation(object oHut)
{
    // Prefer the saved cast location, but fall back to the hut object's live location if needed.
    location lOutside = GetLocalLocation(oHut, TH_VAR_OUTSIDE);
    if (GetAreaFromLocation(lOutside) == OBJECT_INVALID)
    {
        lOutside = GetLocation(oHut);
    }
    return lOutside;
}

location TinyHutGetOutsideArrivalLocation(object oCreature, object oHut)
{
    location lOutsideCenter = TinyHutGetOutsideLocation(oHut);
    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oExit))
    {
        return lOutsideCenter;
    }

    vector vInsideCenter = GetPositionFromLocation(TinyHutGetInsideLocation(oExit));
    vector vCreature = GetPosition(oCreature);
    vector vOffset = vCreature - vInsideCenter;
    vOffset.z = 0.0f;

    float fMagnitude = VectorMagnitude(vOffset);
    float fFacing = GetFacing(oCreature);

    // If the creature is near the middle, fall back to facing so manual portal use still exits outward.
    if (fMagnitude < 0.5f)
    {
        vOffset.x = cos(fFacing);
        vOffset.y = sin(fFacing);
        fMagnitude = VectorMagnitude(vOffset);
    }

    if (fMagnitude < 0.01f)
    {
        return lOutsideCenter;
    }

    vector vDir = vOffset / fMagnitude;
    vector vOutsideCenter = GetPositionFromLocation(lOutsideCenter);
    vector vTarget = vOutsideCenter + (vDir * (TH_RING_RADIUS + TH_EXIT_OFFSET));
    float fOutFacing = VectorToAngle(vDir);

    return Location(GetAreaFromLocation(lOutsideCenter), vTarget, fOutFacing);
}

location TinyHutGetSavedReturnLocation(object oCreature, object oHut)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut))
    {
        return TinyHutGetOutsideLocation(oHut);
    }

    if (GetLocalInt(oCreature, TH_VAR_RETURN_VALID))
    {
        // Preferred path: rebuild the stored return point from the creature's saved offset
        // around the original cast location. This keeps collapse from dumping everyone at center.
        location lOutsideCenter = TinyHutGetOutsideLocation(oHut);
        vector vOutsideCenter = GetPositionFromLocation(lOutsideCenter);
        vector vTarget;
        vTarget.x = vOutsideCenter.x + GetLocalFloat(oCreature, TH_VAR_RETURN_OX);
        vTarget.y = vOutsideCenter.y + GetLocalFloat(oCreature, TH_VAR_RETURN_OY);
        vTarget.z = vOutsideCenter.z + GetLocalFloat(oCreature, TH_VAR_RETURN_OZ);
        float fFacing = GetLocalFloat(oCreature, TH_VAR_RETURN_F);
        return Location(GetAreaFromLocation(lOutsideCenter), vTarget, fFacing);
    }

    object oArea = GetLocalObject(oCreature, TH_VAR_RETURN_AREA);
    string sAreaTag = GetLocalString(oCreature, TH_VAR_RETURN_TAG);
    if (!GetIsObjectValid(oArea) && sAreaTag != "")
    {
        // Area object handles can go stale across transitions, so keep a tag fallback too.
        oArea = GetObjectByTag(sAreaTag);
    }
    if (GetIsObjectValid(oArea))
    {
        vector vReturn;
        vReturn.x = GetLocalFloat(oCreature, TH_VAR_RETURN_X);
        vReturn.y = GetLocalFloat(oCreature, TH_VAR_RETURN_Y);
        vReturn.z = GetLocalFloat(oCreature, TH_VAR_RETURN_Z);
        float fFacing = GetLocalFloat(oCreature, TH_VAR_RETURN_F);
        return Location(oArea, vReturn, fFacing);
    }

    return TinyHutGetOutsideArrivalLocation(oCreature, oHut);
}

object TinyHutGetLinkedExit(object oHut)
{
    // Cache the linked exit on the hut object after the first lookup.
    object oExit = GetLocalObject(oHut, TH_VAR_EXIT);
    if (GetIsObjectValid(oExit)) return oExit;

    int nIndex = GetLocalInt(oHut, TH_VAR_INSTANCE);
    oExit = TinyHutGetExitByIndex(nIndex);
    if (GetIsObjectValid(oExit))
    {
        SetLocalObject(oHut, TH_VAR_EXIT, oExit);
    }
    return oExit;
}

object TinyHutFindVFX(location lLoc, string sTag)
{
    // Shell AoEs are located again by tag so the hut can cache and clean up the exact effect objects.
    object oAoE = GetFirstObjectInShape(SHAPE_SPHERE, 1.0f, lLoc, FALSE, OBJECT_TYPE_AREA_OF_EFFECT);
    while (GetIsObjectValid(oAoE))
    {
        if (GetTag(oAoE) == sTag)
        {
            return oAoE;
        }
        oAoE = GetNextObjectInShape(SHAPE_SPHERE, 1.0f, lLoc, FALSE, OBJECT_TYPE_AREA_OF_EFFECT);
    }
    return OBJECT_INVALID;
}

int TinyHutCanReachExit(object oCreature, object oExit, int bInform = FALSE)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oExit)) return FALSE;

    object oArea = GetArea(oExit);

    // The teleport helper respects anti-teleport flags, so temporarily suspend that check
    // for the destination instance while we validate the jump.
    int nForbid = GetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);
    DeleteLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);

    int bCanTeleport = GetCanTeleport(oCreature, TinyHutGetInsideLocation(oExit), TRUE, bInform);

    SetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA, nForbid);
    return bCanTeleport;
}

int TinyHutCanTransport(object oCreature, object oHut, int bInform = FALSE)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut)) return FALSE;

    // A hut can only transport creatures once it has been linked to a valid interior exit.
    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oExit)) return FALSE;

    return TinyHutCanReachExit(oCreature, oExit, bInform);
}

int TinyHutGetOccupantCount(object oHut)
{
    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oExit)) return 0;

    int nCount = 0;
    object oArea = GetArea(oExit);
    object oCreature = GetFirstObjectInArea(oArea);
    while (GetIsObjectValid(oCreature))
    {
        if (GetObjectType(oCreature) == OBJECT_TYPE_CREATURE
        &&  GetLocalObject(oCreature, TH_VAR_HUT) == oHut)
        {
            nCount++;
        }
        oCreature = GetNextObjectInArea(oArea);
    }

    return nCount;
}

int TinyHutCanEnter(object oCreature, object oHut, int bInform = FALSE)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut)) return FALSE;

    object oCaster = GetLocalObject(oHut, TH_VAR_CASTER);
    if (oCreature == oCaster) return TRUE;

    // Tiny Hut is limited to the caster plus up to 9 other Medium creatures.
    if (GetCreatureSize(oCreature) != CREATURE_SIZE_MEDIUM)
    {
        if (bInform)
            FloatingTextStringOnCreature("Only Medium creatures can enter this Tiny Hut.", oCreature, FALSE);
        return FALSE;
    }

    if (TinyHutGetOccupantCount(oHut) >= TH_MAX_OCCUPANTS)
    {
        if (bInform)
            FloatingTextStringOnCreature("This Tiny Hut is already full.", oCreature, FALSE);
        return FALSE;
    }

    return TRUE;
}

float TinyHutGetDistanceToLocation(object oCreature, location lTarget)
{
    if (!GetIsObjectValid(oCreature)) return 100000.0f;

    // Distance checks drive the outside auto-entry ring and the inside auto-return ring.
    return VectorMagnitude(GetPosition(oCreature) - GetPositionFromLocation(lTarget));
}

void TinyHutClearOccupant(object oCreature)
{
    // Occupants track which hut they belong to so the collapse script can find them later.
    DeleteLocalObject(oCreature, TH_VAR_HUT);
    DeleteLocalObject(oCreature, TH_VAR_RETURN_AREA);
    DeleteLocalString(oCreature, TH_VAR_RETURN_TAG);
    DeleteLocalInt(oCreature, TH_VAR_RETURN_VALID);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_OX);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_OY);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_OZ);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_X);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_Y);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_Z);
    DeleteLocalFloat(oCreature, TH_VAR_RETURN_F);
}

void TinyHutStoreReturnLocation(object oCreature, object oHut)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut)) return;

    // Preserve the creature's exact outside spot so collapse can put them back cleanly.
    object oArea = GetArea(oHut);
    if (GetArea(oCreature) == oArea)
    {
        vector vOutsideCenter = GetPosition(oHut);
        vector vPos = GetPosition(oCreature);
        vector vOffset = vPos - vOutsideCenter;
        SetLocalObject(oCreature, TH_VAR_RETURN_AREA, oArea);
        SetLocalString(oCreature, TH_VAR_RETURN_TAG, GetTag(oArea));
        SetLocalInt(oCreature, TH_VAR_RETURN_VALID, TRUE);
        SetLocalFloat(oCreature, TH_VAR_RETURN_OX, vOffset.x);
        SetLocalFloat(oCreature, TH_VAR_RETURN_OY, vOffset.y);
        SetLocalFloat(oCreature, TH_VAR_RETURN_OZ, vOffset.z);
        SetLocalFloat(oCreature, TH_VAR_RETURN_X, vPos.x);
        SetLocalFloat(oCreature, TH_VAR_RETURN_Y, vPos.y);
        SetLocalFloat(oCreature, TH_VAR_RETURN_Z, vPos.z);
        SetLocalFloat(oCreature, TH_VAR_RETURN_F, GetFacing(oCreature));
    }
}

void TinyHutSetRingLock(object oCreature)
{
    // Default entry and exit flows use the standard lock duration.
    TinyHutSetRingLockForTime(oCreature, TH_RING_LOCK_TIME);
}

void TinyHutSetRingLockForTime(object oCreature, float fDuration)
{
    if (!GetIsObjectValid(oCreature)) return;

    if (fDuration <= 0.0f)
    {
        DeleteLocalInt(oCreature, TH_VAR_RING_LOCK);
        return;
    }

    // Ring locks stop creatures from being transported again before they can move away.
    SetLocalInt(oCreature, TH_VAR_RING_LOCK, TRUE);
    DelayCommand(fDuration, DeleteLocalInt(oCreature, TH_VAR_RING_LOCK));
}

int TinyHutHasRingLock(object oCreature)
{
    return GetLocalInt(oCreature, TH_VAR_RING_LOCK);
}

void TinyHutSendCreatureInside(object oCreature, object oHut)
{
    if (!TinyHutCanTransport(oCreature, oHut, TRUE))
        return;
    if (!TinyHutCanEnter(oCreature, oHut))
        return;

    object oExit = TinyHutGetLinkedExit(oHut);
    location lInside = TinyHutGetInsideArrivalLocation(oCreature, oHut);
    object oArea = GetArea(oExit);

    // Allow the scripted jump even if the instance area normally blocks teleportation.
    int nForbid = GetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);
    DeleteLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);

    TinyHutStoreReturnLocation(oCreature, oHut);
    SetLocalObject(oCreature, TH_VAR_HUT, oHut);
    TinyHutSetRingLock(oCreature);
    AssignCommand(oCreature, ClearAllActions(TRUE));
    AssignCommand(oCreature, ActionJumpToLocation(lInside));

    SetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA, nForbid);
}

void TinyHutSendCreatureInsideCentered(object oCreature, object oHut)
{
    if (!TinyHutCanTransport(oCreature, oHut, TRUE)) return;
    if (!TinyHutCanEnter(oCreature, oHut)) return;

    object oExit = TinyHutGetLinkedExit(oHut);
    location lInside = TinyHutGetInitialInsideArrivalLocation(oCreature, oHut);
    object oArea = GetArea(oExit);

    int nForbid = GetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);
    DeleteLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);

    // Initial cast-in preserves the group's relative formation instead of snapping everyone apart.
    TinyHutStoreReturnLocation(oCreature, oHut);
    SetLocalObject(oCreature, TH_VAR_HUT, oHut);
    TinyHutSetRingLockForTime(oCreature, TH_CAST_RING_LOCK_TIME);
    AssignCommand(oCreature, ClearAllActions(TRUE));
    AssignCommand(oCreature, ActionJumpToLocation(lInside));

    SetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA, nForbid);
}

void TinyHutSendCreatureOutside(object oCreature, object oHut)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut)) return;

    // Walking out through the hut wall should place the creature on that same side outside.
    location lOutside = TinyHutGetOutsideArrivalLocation(oCreature, oHut);
    TinyHutClearOccupant(oCreature);
    TinyHutSetRingLockForTime(oCreature, TH_EXIT_RING_LOCK_TIME);
    AssignCommand(oCreature, ClearAllActions(TRUE));
    AssignCommand(oCreature, ActionJumpToLocation(lOutside));
}

void TinyHutSendCreatureOutsideSaved(object oCreature, object oHut)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut)) return;

    // Portal use and collapse prefer the creature's stored original outside spot.
    location lOutside = TinyHutGetSavedReturnLocation(oCreature, oHut);
    TinyHutClearOccupant(oCreature);
    TinyHutSetRingLockForTime(oCreature, TH_EXIT_RING_LOCK_TIME);
    AssignCommand(oCreature, ClearAllActions(TRUE));
    AssignCommand(oCreature, ActionJumpToLocation(lOutside));
}

void TinyHutHandleCasterExit(object oCaster, object oHut)
{
    if (!GetIsObjectValid(oCaster) || !GetIsObjectValid(oHut)) return;

    TinyHutSendCreatureOutsideSaved(oCaster, oHut);
    if (TH_EXIT_DELAY_TIME <= 0.0f)
    {
        TinyHutCollapse(oHut);
        return;
    }

    DelayCommand(TH_EXIT_DELAY_TIME, TinyHutCollapse(oHut));
}

void TinyHutHandleCasterRingExit(object oCaster, object oHut)
{
    if (!GetIsObjectValid(oCaster) || !GetIsObjectValid(oHut)) return;

    // Walking out through the hut wall should preserve the side exited from.
    TinyHutSendCreatureOutside(oCaster, oHut);
    if (TH_EXIT_DELAY_TIME <= 0.0f)
    {
        TinyHutCollapse(oHut);
        return;
    }

    DelayCommand(TH_EXIT_DELAY_TIME, TinyHutCollapse(oHut));
}

void TinyHutPulse(object oHut)
{
    if (!GetIsObjectValid(oHut)) return;
    if (GetLocalInt(oHut, TH_VAR_COLLAPSING)) return;

    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oExit))
    {
        TinyHutCollapse(oHut);
        return;
    }

    location lOutside = TinyHutGetOutsideLocation(oHut);
    location lInside = TinyHutGetInsideLocation(oExit);
    // Outside ring: entering the 20-foot shell around the hut pulls creatures into the instance.
    object oCreature = GetFirstObjectInShape(SHAPE_SPHERE, TH_RING_RADIUS, lOutside, FALSE, OBJECT_TYPE_CREATURE);
    while (GetIsObjectValid(oCreature))
    {
        // If a creature is standing outside in the hut's area, any remaining hut link is stale.
        if (GetArea(oCreature) == GetArea(oHut)
        &&  GetLocalObject(oCreature, TH_VAR_HUT) == oHut
        &&  !TinyHutHasRingLock(oCreature))
        {
            TinyHutClearOccupant(oCreature);
        }

        if (!GetIsDead(oCreature)
        &&  GetArea(oCreature) == GetArea(oHut)
        &&  !TinyHutHasRingLock(oCreature)
        &&  TinyHutGetDistanceToLocation(oCreature, lOutside) >= TH_OUTSIDE_RING_INNER_RADIUS
        &&  GetLocalObject(oCreature, TH_VAR_HUT) != oHut)
        {
            TinyHutSendCreatureInside(oCreature, oHut);
        }
        oCreature = GetNextObjectInShape(SHAPE_SPHERE, TH_RING_RADIUS, lOutside, FALSE, OBJECT_TYPE_CREATURE);
    }

    // Inside ring: only the outer band of the hut returns creatures outside.
    oCreature = GetFirstObjectInShape(SHAPE_SPHERE, TH_INSIDE_RING_RADIUS, lInside, FALSE, OBJECT_TYPE_CREATURE);
    while (GetIsObjectValid(oCreature))
    {
        if (!GetIsDead(oCreature)
        &&  GetArea(oCreature) == GetArea(oExit)
        &&  !TinyHutHasRingLock(oCreature)
        &&  TinyHutGetDistanceToLocation(oCreature, lInside) >= TH_RING_INNER_RADIUS)
        {
            object oCaster = GetLocalObject(oHut, TH_VAR_CASTER);
            if (oCreature == oCaster)
            {
                TinyHutHandleCasterRingExit(oCreature, oHut);
                return;
            }

            TinyHutSendCreatureOutside(oCreature, oHut);
        }
        oCreature = GetNextObjectInShape(SHAPE_SPHERE, TH_INSIDE_RING_RADIUS, lInside, FALSE, OBJECT_TYPE_CREATURE);
    }

    DelayCommand(TH_RING_PULSE_TIME, TinyHutPulse(oHut));
}

void TinyHutCollapse(object oHut)
{
    if (!GetIsObjectValid(oHut)) return;
    if (GetLocalInt(oHut, TH_VAR_COLLAPSING)) return;

    // Guard against double-collapse from exit use, duration expiry, and dispel firing together.
    SetLocalInt(oHut, TH_VAR_COLLAPSING, TRUE);

    object oExit = TinyHutGetLinkedExit(oHut);

    if (GetIsObjectValid(oExit))
    {
        object oArea = GetArea(oExit);

        // Allow scripted ejection even if the hut interior has anti-teleport protections.
        int nForbid = GetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);
        DeleteLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);

        // Sweep all creatures in the hut area and eject only those linked to this specific hut.
        object oPC = GetFirstObjectInArea(oArea);
        while (GetIsObjectValid(oPC))
        {
            if (GetObjectType(oPC) == OBJECT_TYPE_CREATURE
            &&  GetLocalObject(oPC, TH_VAR_HUT) == oHut)
            {
                location lOutside = TinyHutGetSavedReturnLocation(oPC, oHut);
                TinyHutClearOccupant(oPC);
                AssignCommand(oPC, ClearAllActions(TRUE));
                AssignCommand(oPC, ActionJumpToLocation(lOutside));
            }
            oPC = GetNextObjectInArea(oArea);
        }

        SetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA, nForbid);
        DeleteLocalObject(oExit, TH_VAR_HUT);
    }

    object oVfxAoE = GetLocalObject(oHut, TH_VAR_VFX_AOE);
    if (GetIsObjectValid(oVfxAoE))
    {
        DestroyObject(oVfxAoE);
    }

    object oVfxAoEIn = GetLocalObject(oHut, TH_VAR_VFX_AOE_IN);
    if (GetIsObjectValid(oVfxAoEIn))
    {
        DestroyObject(oVfxAoEIn);
    }

    ApplyEffectToObject(DURATION_TYPE_INSTANT, EffectVisualEffect(VFX_FNF_DISPEL), oHut);
    DestroyObject(oHut, 0.5f);
}

void TinyHutTransportInitialParty(object oCaster, object oHut, float fRange)
{
    if (!GetIsObjectValid(oCaster) || !GetIsObjectValid(oHut)) return;

    // The caster always goes first so the hut has a clear owner inside the instance.
    TinyHutSendCreatureInsideCentered(oCaster, oHut);

    object oArea = GetArea(oCaster);

    // The cast pulse grabs nearby creatures in formation; the outer wall ring handles later walk-in entry.
    object oCreature = GetFirstObjectInShape(SHAPE_SPHERE, fRange, GetLocation(oCaster), FALSE, OBJECT_TYPE_CREATURE);
    while (GetIsObjectValid(oCreature))
    {
        if (oCreature != oCaster
        &&  !GetIsDead(oCreature)
        &&  GetArea(oCreature) == oArea)
        {
            TinyHutSendCreatureInsideCentered(oCreature, oHut);
        }
        oCreature = GetNextObjectInShape(SHAPE_SPHERE, fRange, GetLocation(oCaster), FALSE, OBJECT_TYPE_CREATURE);
    }
}

void TinyHutCreateExteriorVFX(object oHut, float fDuration)
{
    if (!GetIsObjectValid(oHut)) return;

    // The outside shell is centered on the stored cast point, not whatever location the placeable
    // might later be reported from after area state changes.
    location lOutside = TinyHutGetOutsideLocation(oHut);
    ApplyEffectAtLocation(DURATION_TYPE_TEMPORARY, EffectAreaOfEffect(AOE_PER_TINY_HUT), lOutside, fDuration);

    object oAoE = TinyHutFindVFX(lOutside, TH_VFX_AOE_TAG);
    if (!GetIsObjectValid(oAoE)) return;

    SetLocalObject(oHut, TH_VAR_VFX_AOE, oAoE);
    SetLocalObject(oAoE, TH_VAR_HUT, oHut);
}

void TinyHutCreateInteriorVFX(object oHut, float fDuration)
{
    if (!GetIsObjectValid(oHut)) return;

    object oExit = TinyHutGetLinkedExit(oHut);
    if (!GetIsObjectValid(oExit)) return;

    // The instance exit doubles as the inside hut center, so the inner shell is anchored there.
    location lInside = TinyHutGetInsideLocation(oExit);
    ApplyEffectAtLocation(DURATION_TYPE_TEMPORARY, EffectAreaOfEffect(AOE_PER_TINY_HUT_INSIDE), lInside, fDuration);
    object oAoE = TinyHutFindVFX(lInside, TH_VFX_AOE_IN_TAG);
    if (!GetIsObjectValid(oAoE)) return;

    SetLocalObject(oHut, TH_VAR_VFX_AOE_IN, oAoE);
    SetLocalObject(oAoE, TH_VAR_HUT, oHut);
}

object TinyHutCreateEntrance(object oCaster, object oExit, location lOutside)
{
    // Spawn the outside hut placeable that anchors the spell in the world.
    object oEntrance = CreateObject(OBJECT_TYPE_PLACEABLE, TH_PLACEABLE_RESREF, lOutside, TRUE, TH_ENTRANCE_TAG);
    if (!GetIsObjectValid(oEntrance)) return OBJECT_INVALID;

    int nCasterLevel = PRCGetCasterLevel(oCaster);
    int nInstance = 0;
    string sTag = GetTag(oExit);
    if (GetStringLength(sTag) >= GetStringLength(TH_EXIT_PREFIX) + 2)
    {
        // Pull the numeric suffix from TinyHutExit## so the hut can re-find its exit later.
        nInstance = StringToInt(GetStringRight(sTag, 2));
    }

    // Store everything the runtime scripts need for re-entry, dispel, and collapse checks.
    SetLocalObject(oEntrance, TH_VAR_CASTER, oCaster);
    SetLocalInt(oEntrance, TH_VAR_CASTER_LEVEL, nCasterLevel);
    SetLocalLocation(oEntrance, TH_VAR_OUTSIDE, lOutside);
    SetLocalInt(oEntrance, TH_VAR_INSTANCE, nInstance);
    SetLocalObject(oEntrance, TH_VAR_EXIT, oExit);

    // Keep a simple center glow on the anchor until the custom exterior VFX is ready.
    ApplyEffectToObject(DURATION_TYPE_PERMANENT, EffectVisualEffect(VFX_DUR_GLOW_WHITE), oEntrance);

    // Tiny Hut lasts 2 hours per caster level unless dispelled or collapsed early.
    float fDuration = HoursToSeconds(nCasterLevel * 2);
    TinyHutCreateExteriorVFX(oEntrance, fDuration);
    TinyHutCreateInteriorVFX(oEntrance, fDuration);
    DelayCommand(fDuration, TinyHutCollapse(oEntrance));
    DelayCommand(TH_RING_PULSE_TIME, TinyHutPulse(oEntrance));
    return oEntrance;
}

void TinyHutBindExitToEntrance(object oExit, object oEntrance, int nInstance)
{
    if (!GetIsObjectValid(oExit) || !GetIsObjectValid(oEntrance)) return;

    // The inside exit needs a backlink to the active hut so OnUsed can decide whether to enter or exit.
    SetLocalObject(oExit, TH_VAR_HUT, oEntrance);
    SetLocalInt(oExit, TH_VAR_INSTANCE, nInstance);
}
