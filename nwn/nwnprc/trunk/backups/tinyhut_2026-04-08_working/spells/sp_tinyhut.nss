/*
    sp_tinyhut

    Leomund's Tiny Hut spell implementation.

    By: Sania
    Created: 2026-04-08
    Modified: 2026-04-08

    Creates the outside Tiny Hut anchor, reserves an interior instance,
    and transports the caster plus nearby party members inside.

    <BEGIN NOTES TO SCRIPTER - MAY BE DELETED LATER>
    Modify as necessary.
    Most shared Tiny Hut logic lives in inc_tinyhut.
    This file is kept focused on cast-time setup and validation.
    <END NOTES TO SCRIPTER>
*/

#include "prc_inc_spells"
#include "inc_tinyhut"

void main()
{
    // Honor the PRC/X2 pre-cast pipeline before doing any Tiny Hut work.
    if (!X2PreSpellCastCode()) return;

    PRCSetSchool(SPELL_SCHOOL_EVOCATION);

    // Tiny Hut always anchors itself at the caster's current location.
    object oCaster = OBJECT_SELF;
    location lOutside = GetLocation(oCaster);

    // Reserve an unused hut instance by locating a free interior exit.
    object oExit = TinyHutFindVacantExit();

    if (!GetIsObjectValid(oExit))
    {
        FloatingTextStringOnCreature("No Tiny Hut instance is available.", oCaster, FALSE);
        PRCSetSchool();
        return;
    }

    // Make sure the caster is allowed to teleport into the chosen instance.
    if (!TinyHutCanReachExit(oCaster, oExit, TRUE))
    {
        PRCSetSchool();
        return;
    }

    // Create the outside hut placeable that acts as the anchor and re-entry point.
    object oEntrance = TinyHutCreateEntrance(oCaster, oExit, lOutside);
    if (!GetIsObjectValid(oEntrance))
    {
        FloatingTextStringOnCreature("The Tiny Hut fails to take shape.", oCaster, FALSE);
        PRCSetSchool();
        return;
    }

    // Link the inside exit back to the new outside hut object.
    TinyHutBindExitToEntrance(oExit, oEntrance, GetLocalInt(oEntrance, TH_VAR_INSTANCE));

    // Fire the standard spell event and give the cast point a visible arrival burst.
    PRCSignalSpellEvent(oCaster, FALSE);
    ApplyEffectAtLocation(DURATION_TYPE_INSTANT, EffectVisualEffect(VFX_FNF_SUMMON_MONSTER_3), lOutside);

    // Move the caster and nearby party members into the hut immediately.
    TinyHutTransportInitialParty(oCaster, oEntrance, FeetToMeters(20.0f));

    PRCSetSchool();
}
