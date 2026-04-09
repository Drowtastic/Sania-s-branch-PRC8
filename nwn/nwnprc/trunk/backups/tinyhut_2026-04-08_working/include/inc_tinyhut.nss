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
#include "prc_inc_teleport"

// Shared local variable keys used by the outside hut object, inside exit, and occupants.
const string TH_VAR_CASTER        = "TH_CASTER";
const string TH_VAR_CASTER_LEVEL  = "TH_CASTER_LEVEL";
const string TH_VAR_EXIT          = "TH_EXIT";
const string TH_VAR_HUT           = "TH_HUT";
const string TH_VAR_INSTANCE      = "TH_INSTANCE_INDEX";
const string TH_VAR_OUTSIDE       = "TH_OUTSIDE_LOC";
const string TH_VAR_COLLAPSING    = "TH_COLLAPSING";

// Module-level state used to cache how many hut instances exist and which one to try next.
const string TH_MODULE_MAX        = "TH_MAXHUT";
const string TH_MODULE_NEXT       = "TH_NEXTHUT";

// Runtime identifiers for the outside hut and the inside exit objects.
const string TH_PLACEABLE_RESREF  = "tinyhut_ext";
const string TH_ENTRANCE_TAG      = "TinyHutEntrance";
const string TH_EXIT_PREFIX       = "TinyHutExit";

string TinyHutBuildExitTag(int nIndex);
int TinyHutGetMaxInstances();
int TinyHutGetNextInstanceIndex();
object TinyHutGetExitByIndex(int nIndex);
int TinyHutAreaHasPlayers(object oArea);
object TinyHutFindVacantExit();
location TinyHutGetInsideLocation(object oExit);
location TinyHutGetOutsideLocation(object oHut);
object TinyHutGetLinkedExit(object oHut);
int TinyHutCanReachExit(object oCreature, object oExit, int bInform = FALSE);
int TinyHutCanTransport(object oCreature, object oHut, int bInform = FALSE);
void TinyHutClearOccupant(object oCreature);
void TinyHutSendCreatureInside(object oCreature, object oHut);
void TinyHutSendCreatureOutside(object oCreature, object oHut);
void TinyHutCollapse(object oHut);
void TinyHutTransportInitialParty(object oCaster, object oHut, float fRange);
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

void TinyHutClearOccupant(object oCreature)
{
    // Occupants track which hut they belong to so the collapse script can find them later.
    DeleteLocalObject(oCreature, TH_VAR_HUT);
}

void TinyHutSendCreatureInside(object oCreature, object oHut)
{
    if (!TinyHutCanTransport(oCreature, oHut, TRUE)) return;

    object oExit = TinyHutGetLinkedExit(oHut);
    location lInside = TinyHutGetInsideLocation(oExit);
    object oArea = GetArea(oExit);

    // Allow the scripted jump even if the instance area normally blocks teleportation.
    int nForbid = GetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);
    DeleteLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);

    SetLocalObject(oCreature, TH_VAR_HUT, oHut);
    AssignCommand(oCreature, DelayCommand(1.0f, ActionJumpToLocation(lInside)));

    SetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA, nForbid);
}

void TinyHutSendCreatureOutside(object oCreature, object oHut)
{
    if (!GetIsObjectValid(oCreature) || !GetIsObjectValid(oHut)) return;

    // Leaving normally clears the occupant link before returning to the original cast point.
    location lOutside = TinyHutGetOutsideLocation(oHut);
    TinyHutClearOccupant(oCreature);
    AssignCommand(oCreature, DelayCommand(1.0f, ActionJumpToLocation(lOutside)));
}

void TinyHutCollapse(object oHut)
{
    if (!GetIsObjectValid(oHut)) return;
    if (GetLocalInt(oHut, TH_VAR_COLLAPSING)) return;

    // Guard against double-collapse from exit use, duration expiry, and dispel firing together.
    SetLocalInt(oHut, TH_VAR_COLLAPSING, TRUE);

    object oExit = TinyHutGetLinkedExit(oHut);
    location lOutside = TinyHutGetOutsideLocation(oHut);

    if (GetIsObjectValid(oExit))
    {
        object oArea = GetArea(oExit);

        // Allow scripted ejection even if the hut interior has anti-teleport protections.
        int nForbid = GetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);
        DeleteLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA);

        // Sweep all PCs in the hut area and eject only those linked to this specific hut.
        object oPC = GetFirstPC();
        while (GetIsObjectValid(oPC))
        {
            if (GetArea(oPC) == oArea && GetLocalObject(oPC, TH_VAR_HUT) == oHut)
            {
                TinyHutClearOccupant(oPC);
                AssignCommand(oPC, DelayCommand(0.2f, ActionJumpToLocation(lOutside)));
            }
            oPC = GetNextPC();
        }

        SetLocalInt(oArea, PRC_DISABLE_TELEPORTATION_IN_AREA, nForbid);
        DeleteLocalObject(oExit, TH_VAR_HUT);
    }

    ApplyEffectToObject(DURATION_TYPE_INSTANT, EffectVisualEffect(VFX_FNF_DISPEL), oHut);
    DestroyObject(oHut, 0.5f);
}

void TinyHutTransportInitialParty(object oCaster, object oHut, float fRange)
{
    if (!GetIsObjectValid(oCaster) || !GetIsObjectValid(oHut)) return;

    // The caster always goes first so the hut has a clear owner inside the instance.
    TinyHutSendCreatureInside(oCaster, oHut);

    object oLeader = GetFactionLeader(oCaster);
    object oArea = GetArea(oCaster);

    // Match the Mansion-style behavior: same-faction PCs in range are pulled in on cast.
    object oPC = GetFirstPC();
    while (GetIsObjectValid(oPC))
    {
        if (oPC != oCaster
        &&  GetArea(oPC) == oArea
        &&  GetFactionLeader(oPC) == oLeader
        &&  GetDistanceBetween(oCaster, oPC) <= fRange)
        {
            TinyHutSendCreatureInside(oPC, oHut);
        }

        oPC = GetNextPC();
    }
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

    ApplyEffectToObject(DURATION_TYPE_PERMANENT, EffectVisualEffect(VFX_DUR_GLOW_WHITE), oEntrance);

    // Tiny Hut lasts 2 hours per caster level unless dispelled or collapsed early.
    DelayCommand(HoursToSeconds(nCasterLevel * 2), TinyHutCollapse(oEntrance));
    return oEntrance;
}

void TinyHutBindExitToEntrance(object oExit, object oEntrance, int nInstance)
{
    if (!GetIsObjectValid(oExit) || !GetIsObjectValid(oEntrance)) return;

    // The inside exit needs a backlink to the active hut so OnUsed can decide whether to enter or exit.
    SetLocalObject(oExit, TH_VAR_HUT, oEntrance);
    SetLocalInt(oExit, TH_VAR_INSTANCE, nInstance);
}
