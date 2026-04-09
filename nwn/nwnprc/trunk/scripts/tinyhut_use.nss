/*
    tinyhut_use

    Handles Tiny Hut object use events.

    By: Sania
    Created: 2026-04-08
    Modified: 2026-04-08

    This script is used by both the outside hut anchor and the inside
    hut exit. Outside use sends creatures into the hut. Inside use
    sends creatures out, and the caster leaving collapses the hut.

    <BEGIN NOTES TO SCRIPTER - MAY BE DELETED LATER>
    Modify as necessary.
    Keep entry and exit behavior in sync with the shared logic in
    inc_tinyhut.
    <END NOTES TO SCRIPTER>
*/

#include "inc_tinyhut"

void main()
{
    object oActivator = GetLastUsedBy();
    if (!GetIsObjectValid(oActivator)) return;

    object oEntrance = OBJECT_INVALID;

    // Outside hut objects carry TH_VAR_CASTER, so treat OBJECT_SELF as the entrance in that case.
    if (GetIsObjectValid(GetLocalObject(OBJECT_SELF, TH_VAR_CASTER)))
    {
        oEntrance = OBJECT_SELF;

        object oExit = TinyHutGetLinkedExit(oEntrance);
        if (!GetIsObjectValid(oExit))
        {
            TinyHutCollapse(oEntrance);
            return;
        }

        if (!TinyHutCanEnter(oActivator, oEntrance, TRUE))
            return;

        // Using the outside hut sends the activator into the linked interior.
        TinyHutSendCreatureInside(oActivator, oEntrance);
        return;
    }

    // Inside exits store the hut backlink on TH_VAR_HUT instead.
    oEntrance = GetLocalObject(OBJECT_SELF, TH_VAR_HUT);
    if (!GetIsObjectValid(oEntrance)) return;

    object oCaster = GetLocalObject(oEntrance, TH_VAR_CASTER);
    if (oActivator == oCaster)
    {
        // Per the design, the caster leaving ends the hut for everyone after a short test delay.
        TinyHutHandleCasterExit(oActivator, oEntrance);
        return;
    }

    // Manual portal use restores the creature to the original outside spot when possible.
    TinyHutSendCreatureOutsideSaved(oActivator, oEntrance);
}
