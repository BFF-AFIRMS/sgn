import { ObservationLevelRelationship, ObservationUnitPosition } from '../types';

/**
 * Resolves the levelCode of a named level out of a BrAPI
 * `observationLevelRelationships` array.
 *
 * That array only contains the levels that actually exist for the observation
 * unit -- a trial without blocks or reps simply omits the 'block'/'rep' entry
 * instead of sending a placeholder -- so the index of an entry says nothing
 * about which level it describes. Levels must always be looked up by
 * `levelName`.
 *
 * @param relationships observationLevelRelationships of the observation unit
 * @param levelNames level names, in order of preference
 * @returns the levelCode of the first matching level, or undefined if no
 *   matching level with a non-empty code is present
 */
export const findLevelCode = (
    relationships: ObservationLevelRelationship[] | undefined,
    ...levelNames: string[]
): string | undefined => {
    if (!relationships) return undefined;
    for (const levelName of levelNames) {
        const relationship = relationships.find(r => r.levelName === levelName);
        if (!relationship) continue;
        const { levelCode } = relationship;
        if (levelCode === undefined || levelCode === null) continue;
        const code = String(levelCode);
        if (code !== '') return code;
    }
    return undefined;
};

/**
 * Plot number displayed for an observation unit.
 *
 * 'analysis_instance' units have no `observationLevel.levelCode` (the level
 * has no number of its own), so their plot number is taken from the 'plot'
 * level relationship.
 */
export const plotNumberOf = (position: ObservationUnitPosition | undefined): string | undefined => {
    const levelCode = position?.observationLevel?.levelCode;
    if (levelCode !== undefined && levelCode !== null && String(levelCode) !== '') {
        return String(levelCode);
    }
    return findLevelCode(position?.observationLevelRelationships, 'plot', 'analysis_instance');
};
