=head1 DESCRIPTION

Field map coverage for layouts that are not a plain grid of accessions: plots
that share a position, intercropped accessions, and plants entered directly on
a plot (no subplot level). Every trial is created by the test, so this file
asserts nothing about the shared fixture data and leaves nothing behind that
C<clean_up_db> cannot remove.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

$t->while_logged_in_as("curator", sub {
	# =========================================================================
	# Overlapping Plots Handling & Interactive Hover Tooltip
	# =========================================================================
	my $overlap_trial_id = create_trial_with_overlapping_plots(
		'Test_Overlap_Fieldmap_Trial',
		['TEST_OVERLAP_01', 'TEST_OVERLAP_02', 'TEST_OVERLAP_03', 'TEST_OVERLAP_04', 'TEST_OVERLAP_05']
	);

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$overlap_trial_id", 'Navigate to created overlapping plots trial page');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on overlapping plots trial');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on overlapping plots trial');

	# Verify Legend contains Overlapping Plots item and styling swatch
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(normalize-space(),"Overlapping Plots")]', 'xpath', 'Find Overlapping Plots item in legend');
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(normalize-space(),"Overlapping Plots")]//span[contains(@class,"tw:bg-[#000000]") and contains(@class,"tw:border-[#ff0000]")]', 'xpath', 'Find black swatch with red border for Overlapping Plots in legend');

	# Verify Overlapping Cell Styling at grid (0, 1) -> (col 1, row 1)
	find_overlapping_cell_ok(0, 1);

	# Verify Non-Overlapping Cells have standard styling (not black fill or red stroke)
	find_plot_cell_ok(1, 1); # Plot 103
	find_plot_cell_ok(0, 0); # Plot 201
	find_plot_cell_ok(1, 0); # Plot 202
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(52, 52)"]/*[local-name()="rect" and @fill="' . $overlap_fill . '"]', 'xpath')}), 'Non-overlapping plot (1,1) does not have overlap fill');

	# Verify Plot Labels: Overlapping cell suppresses individual labels, non-overlapping cells display labels
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="101"]', 'xpath')}), 'No plot label 101 rendered for overlapping plot cell');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="102"]', 'xpath')}), 'No plot label 102 rendered for overlapping plot cell');
	find_plot_label_ok('103', 1, 1);
	find_plot_label_ok('201', 0, 0);
	find_plot_label_ok('202', 1, 0);

	# Interactive Hover Tooltip on Overlapping Plot
	hover_plot_cell(0, 1);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Overlapping Plots:")]', 'xpath', 'Find Overlapping Plots header in tooltip on hover');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip") and contains(.,"101") and contains(.,"102")]', 'xpath', 'Find overlapping plot numbers 101 and 102 in tooltip');

	# Unhover dismisses tooltip
	unhover_plot_cell(0, 1);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after mouse leave from overlapping plot');

	# Interactive Hover Tooltip on Non-Overlapping Plot (Plot 103)
	hover_plot_cell(1, 1);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plot Name:")]', 'xpath', 'Find Plot Name header in tooltip on non-overlapping plot');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plot Number:")]', 'xpath', 'Find Plot Number header in tooltip on non-overlapping plot');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip") and contains(.,"103")]', 'xpath', 'Find plot number 103 in tooltip');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Block Number:")]/parent::div[contains(.,"1")]', 'xpath', 'Find Block Number in tooltip on non-overlapping plot');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Rep Number:")]/parent::div[contains(.,"1")]', 'xpath', 'Find Rep Number in tooltip on non-overlapping plot');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Accession Name:")]/parent::div[contains(.,"TEST_OVERLAP_03")]', 'xpath', 'Find Accession Name in tooltip on non-overlapping plot');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Overlapping Plots:")]', 'xpath')}), 'No Overlapping Plots header in tooltip for non-overlapping plot');

	# Unhover dismisses tooltip
	unhover_plot_cell(1, 1);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after mouse leave from non-overlapping plot');

	# Click Overlapping Plot opens Details Modal
	click_plot_cell_ok(0, 1);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal opens when clicking overlapping plot');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');

	# =========================================================================
	# Intercrop Accession Display in Tooltip & Spatial Layout CSV
	# =========================================================================
	my $intercrop_trial_id = create_trial_with_intercrop_plots(
		'Test_Intercrop_Fieldmap_Trial',
		['TEST_PRIMARY_01', 'TEST_PRIMARY_02', 'TEST_PRIMARY_03', 'TEST_PRIMARY_04'],
		['TEST_INTERCROP_01', 'TEST_INTERCROP_02']
	);

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$intercrop_trial_id", 'Navigate to created intercrop trial page');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on intercrop trial');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on intercrop trial');

	# Interactive Hover Tooltip on Plot 101 with single intercrop (col 0, row 1)
	hover_plot_cell(0, 1);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_PRIMARY_01")]', 'xpath', 'Tooltip displays primary accession for Plot 101');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_INTERCROP_01")]', 'xpath', 'Tooltip displays intercrop accession for Plot 101');
	unhover_plot_cell(0, 1);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover from Plot 101');

	# Interactive Hover Tooltip on Plot 201 with NO intercrop (col 0, row 0)
	hover_plot_cell(0, 0);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_PRIMARY_03")]', 'xpath', 'Tooltip displays primary accession for Plot 201');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_INTERCROP")]', 'xpath')}), 'Tooltip on non-intercropped plot has no intercrop accessions');
	unhover_plot_cell(0, 0);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover from Plot 201');

	# Interactive Hover Tooltip on Plot 202 with multiple intercrops (col 1, row 0)
	hover_plot_cell(1, 0);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_PRIMARY_04")]', 'xpath', 'Tooltip displays primary accession for Plot 202');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_INTERCROP_01")]', 'xpath', 'Tooltip displays first intercrop accession for Plot 202');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//div[strong[contains(text(),"Accession Name:")] and contains(.,"TEST_INTERCROP_02")]', 'xpath', 'Tooltip displays second intercrop accession for Plot 202');
	unhover_plot_cell(1, 0);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover from Plot 202');

	# Spatial Layout CSV Download with Intercropped Accessions
	my $expected_intercrop_csv = "/tmp/Trial_${intercrop_trial_id}_spatial_layout_expected.csv";
	open my $efh, '>', $expected_intercrop_csv or die "Could not open '$expected_intercrop_csv': $!";
	print $efh "Rows/Columns,1,2\n";
	print $efh "2,\"TEST_PRIMARY_03\",\"TEST_PRIMARY_04, TEST_INTERCROP_01, TEST_INTERCROP_02\"\n";
	print $efh "1,\"TEST_PRIMARY_01, TEST_INTERCROP_01\",\"TEST_PRIMARY_02\"\n";
	close $efh;

	download_spatial_layout_ok(
		"Trial_${intercrop_trial_id}_spatial_layout.csv",
		$expected_intercrop_csv,
		['Accession Name']
	);
	unlink $expected_intercrop_csv if -e $expected_intercrop_csv;

	# =========================================================================
	# Direct Plant Grid Hierarchy (Without Subplots)
	# =========================================================================
	my $direct_plant_trial_id = create_trial_with_direct_plants(
		'Test_Direct_Plant_Fieldmap_Trial',
		['TEST_DIRECT_PLANT_01', 'TEST_DIRECT_PLANT_02', 'TEST_DIRECT_PLANT_03', 'TEST_DIRECT_PLANT_04']
	);

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$direct_plant_trial_id", 'Navigate to created direct plant trial page');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on direct plant trial');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on direct plant trial');

	# Click Plot 101 (grid col 0, row 1) to open details modal
	click_plot_cell_ok(0, 1);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open for Plot 101');
	$t->find_element_ok('//h5[contains(text(),"Plot Contents & Structure Hierarchy:")]', 'xpath', 'Verify Plot Contents & Structure Hierarchy heading');

	# Verify direct plant coordinate grid table rendered
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]', 'xpath', 'Find direct plant grid table');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//th[text()="2"]', 'xpath', 'Find plant grid row/column header 2');

	# Verify all 4 direct plant cells rendered in the table with plant names
	my $direct_plant_cells = $t->driver->find_elements('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//td[contains(@class,"plant-grid-cell")]', 'xpath');
	is(scalar(@$direct_plant_cells), 4, 'Direct plant grid contains 4 plant cells');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//td[contains(@class,"plant-grid-cell") and contains(.,"plant_1")]', 'xpath', 'Verify plant_1 in grid');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//td[contains(@class,"plant-grid-cell") and contains(.,"plant_4")]', 'xpath', 'Verify plant_4 in grid');

	# Verify NO subplot containers or headings exist
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//div[contains(@class,"tw:font-bold") and contains(text(),"subplot")]', 'xpath')}), 'No subplot headings rendered in direct plant grid');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//pre[contains(text(),"subplot")]', 'xpath')}), 'No subplot references in JSON hierarchy block');
	$t->find_element_ok('//div[contains(@class,"show")]//pre[contains(text(),"plant")]', 'xpath', 'JSON hierarchy block contains plant nodes');

	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal for Plot 101');

	# Interactive Hover Tooltip for Plot 101 displays plant list
	hover_plot_cell(0, 1);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plants:")]', 'xpath', 'Tooltip displays Plants: header for direct plant plot');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip") and contains(.,"plant_1") and contains(.,"plant_4")]', 'xpath', 'Tooltip displays plant names');
	unhover_plot_cell(0, 1);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover from Plot 101');

	# Click Plot 102 (grid col 1, row 1) which has an empty slot at (row 2, col 1)
	click_plot_cell_ok(1, 1);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open for Plot 102');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]', 'xpath', 'Find plant grid table for Plot 102');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//td[contains(@class,"plant-grid-cell")]//span[contains(@class,"tw:text-gray-300") and text()="empty"]', 'xpath', 'Find empty slot placeholder in plant grid');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//td[contains(@class,"plant-grid-cell") and contains(.,"plant_1")]', 'xpath', 'Find plant_1 in Plot 102 grid');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal for Plot 102');

	# Verify Download Plot Order panel renders "Include Plants" but NOT "Include Subplots"
	$t->find_element_ok('//div[contains(@class,"panel")]//label[contains(.,"Include Plants")]/input', 'xpath', 'Find Include Plants checkbox in Download Plot Order panel');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"panel")]//label[contains(.,"Include Subplots")]', 'xpath')}), 'No Include Subplots checkbox when trial has no subplots');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
