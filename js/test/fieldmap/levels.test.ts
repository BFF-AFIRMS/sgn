import test from 'tape';
import { findLevelCode, plotNumberOf } from '../../source/include/fieldmap/utils/levels';
import { ObservationLevelRelationship, ObservationUnitPosition } from '../../source/include/fieldmap/types';

const relationships = (entries: [string, string][]): ObservationLevelRelationship[] =>
    entries.map(([levelName, levelCode]) => ({ levelName, levelCode }));

test('Fieldmap Levels - findLevelCode: looks levels up by levelName, not array position', (t) => {
    t.equal(findLevelCode(undefined, 'rep'), undefined, 'Returns undefined without relationships');
    t.equal(findLevelCode([], 'rep'), undefined, 'Returns undefined for empty relationships');
    t.equal(findLevelCode(relationships([['block', '99']]), 'rep'), undefined, 'Missing level resolves to undefined');

    const full = relationships([['rep', '0'], ['block', '99'], ['plot', '4752']]);
    t.equal(findLevelCode(full, 'rep'), '0', 'Finds rep 0 (0 is a real value, not "missing")');
    t.equal(findLevelCode(full, 'block'), '99', 'Finds block 99');
    t.equal(findLevelCode(full, 'plot'), '4752', 'Finds plot 4752');

    // A trial without reps omits 'rep' entirely, shifting every other level down one slot
    const noRep = relationships([['block', '99'], ['plot', '4752']]);
    t.equal(findLevelCode(noRep, 'rep'), undefined, 'No rep level is not mistaken for the block level');
    t.equal(findLevelCode(noRep, 'block'), '99', 'Block is still resolved as block');
    t.equal(findLevelCode(noRep, 'plot'), '4752', 'Plot is still resolved as plot');

    const noBlock = relationships([['rep', '2'], ['plot', '4752']]);
    t.equal(findLevelCode(noBlock, 'block'), undefined, 'No block level resolves to undefined');
    t.equal(findLevelCode(noBlock, 'rep'), '2', 'Rep is still resolved as rep');

    const reversed = relationships([['plot', '4752'], ['block', '99'], ['rep', '0']]);
    t.equal(findLevelCode(reversed, 'rep'), '0', 'Independent of ordering: rep');
    t.equal(findLevelCode(reversed, 'block'), '99', 'Independent of ordering: block');
    t.equal(findLevelCode(reversed, 'plot'), '4752', 'Independent of ordering: plot');

    t.equal(
        findLevelCode(relationships([['block', '']]), 'block'),
        undefined,
        'Empty levelCode is treated as missing'
    );

    t.end();
});

test('Fieldmap Levels - plotNumberOf: analysis instances fall back to the plot relationship', (t) => {
    const plotUnit: ObservationUnitPosition = {
        observationLevel: { levelName: 'plot', levelCode: 'Plot_123' },
        observationLevelRelationships: relationships([['rep', '0'], ['block', '99'], ['plot', 'Plot_123']])
    };
    t.equal(plotNumberOf(plotUnit), 'Plot_123', 'Uses the observation level code for plot units');

    const analysisInstance: ObservationUnitPosition = {
        observationLevel: { levelName: 'analysis_instance' },
        observationLevelRelationships: relationships([['rep', '0'], ['block', '99'], ['plot', '4752']])
    };
    t.equal(plotNumberOf(analysisInstance), '4752', 'Uses the plot relationship code for analysis instances');

    const analysisInstanceNoPlot: ObservationUnitPosition = {
        observationLevel: { levelName: 'analysis_instance' },
        observationLevelRelationships: relationships([['block', '99']])
    };
    t.equal(plotNumberOf(analysisInstanceNoPlot), undefined, 'Returns undefined when no plot number is available');

    t.equal(plotNumberOf(undefined), undefined, 'Returns undefined without a position');

    t.end();
});
