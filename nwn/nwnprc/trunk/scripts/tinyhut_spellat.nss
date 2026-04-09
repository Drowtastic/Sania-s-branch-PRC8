/*
    tinyhut_spellat

    Handles spells cast at the outside Tiny Hut anchor.

    By: Sania
    Created: 2026-04-08
    Modified: 2026-04-08

    This script checks whether a dispel effect aimed at the outside hut
    succeeds. On success, the hut collapses and ejects its occupants.

    <BEGIN NOTES TO SCRIPTER - MAY BE DELETED LATER>
    Modify as necessary.
    Add or adjust valid dispel sources here if new dispel-style spells
    or powers should interact with Tiny Hut.
    <END NOTES TO SCRIPTER>
*/

#include "inc_tinyhut"
#include "psi_inc_psifunc"

int TinyHutGetDispelCap(int nSpellId);
int TinyHutGetDispelCheckTotal(int nSpellId, object oSpellcaster);

int TinyHutGetDispelCap(int nSpellId)
{
    // Mirror the dispel ceilings used by the relevant spell or power family.
    switch (nSpellId)
    {
        case SPELL_LESSER_DISPEL:             return 5;
        case SPELL_DISPEL_MAGIC:              return 10;
        case SPELL_DISPELLING_TOUCH:          return 10;
        case SPELL_SLASHING_DISPEL:           return 10;
        case SPELL_GREATER_DISPELLING:        return 20;
        case SPELL_GREAT_WALL_OF_DISPEL:      return 20;
        case SPELL_MORDENKAINENS_DISJUNCTION: return 0;
        case 4061:                            return 0; // Superb Dispelling
        case POWER_DISPELPSIONICS:            return 15;
    }

    return -1;
}

int TinyHutGetDispelCheckTotal(int nSpellId, object oSpellcaster)
{
    int nCap = TinyHutGetDispelCap(nSpellId);
    if (nCap < 0) return -1;

    // Psionic dispels use manifester level; everything else uses caster level.
    int nCasterLevel = 0;
    if (nSpellId == POWER_DISPELPSIONICS)
        nCasterLevel = GetManifesterLevel(oSpellcaster);
    else
        nCasterLevel = PRCGetCasterLevel(oSpellcaster);

    if (nCap > 0 && nCasterLevel > nCap)
        nCasterLevel = nCap;

    return d20() + nCasterLevel;
}

void main()
{
    // Ignore spells that are not valid dispel effects for the outside hut object.
    int nSpellId = GetLastSpell();
    int nDispelTotal = TinyHutGetDispelCheckTotal(nSpellId, GetLastSpellCaster());
    if (nDispelTotal < 0) return;

    // Standard dispel check: d20 + capped caster level against 11 + hut caster level.
    int nDC = 11 + GetLocalInt(OBJECT_SELF, TH_VAR_CASTER_LEVEL);
    if (nDispelTotal >= nDC)
    {
        TinyHutCollapse(OBJECT_SELF);
    }
}
