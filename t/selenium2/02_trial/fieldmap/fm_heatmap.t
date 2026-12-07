=head1 DESCRIPTION

Coverage of the phenotype heatmap views: an assayed trait, the spatially
corrected and adjustment views, the controls/check plots panel, the print and
PNG download actions, and the heatmap hover tooltip.

No phenotype data is written: the heatmap views are only read. The fixture
setup does write trial 165's layout state, though. setup_fieldmap_fixture()
replaces the control marking on plot CASS_6Genotypes_107 and the trial's spatial
adjustments, and reset_trial_layout_state() clears the stored display options.
Each of those replaces the rows it owns rather than adding to them, so running
this file again on a database an earlier run already touched leaves the same
rows it would leave on a clean one.

The 'cass sink leaf|3-phosphoglyceric acid' trait is used because it is the
trait those adjustments are stored against, so the spatial correction options
are present. The destructive phenotype tests use a different trait and live in a
separate file.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $spatial_trait_id = setup_fieldmap_fixture($f);
reset_trial_layout_state($f, 165);

$t->while_logged_in_as("curator", sub {
	reload_trial_fieldmap(165);

	# =========================================================================
	# Assayed Trait Heatmap View
	# =========================================================================
	set_layout_view('cass sink leaf|3-phosphoglyceric acid|ug/g|week 16|COMP:0000013');
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(.,"Low trait value (cass sink leaf|3-phosphoglyceric acid|ug/g|week 16|COMP:0000013)")]', 'xpath', 'Find low trait value text in legend');
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(text(),"High trait value")]', 'xpath', 'Find high trait value text in legend');
	$t->find_element_ok('//div[@id="legend_list"]//div[contains(@style,"linear-gradient")]', 'xpath', 'Find color gradient bar in legend');
	$t->find_element_ok('//button[contains(text(),"Download Heatmap Image")]', 'xpath', 'Find Download Heatmap Image button');
	$t->find_element_ok('//button[contains(text(),"Delete Selected Trait")]', 'xpath', 'Find Delete Selected Trait button');

	# Verify plot fill colors match heatmap gradient values
	find_plot_cell_ok(0, 2, '#910d0d');
	find_plot_cell_ok(2, 2, '#8b0000');
	find_plot_cell_ok(0, 1, '#a9afaf');
	find_plot_cell_ok(5, 0, '#ffffff');

	# Interactive Hover Tooltip in Heatmap View
	hover_plot_cell(0, 2);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Trait Name:")]', 'xpath', 'Tooltip displays Trait Name header in heatmap view');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Trait Name:")]/parent::div[contains(.,"cass sink leaf|3-phosphoglyceric acid")]', 'xpath', 'Tooltip displays Trait Name in heatmap view');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Trait Value:")]', 'xpath', 'Tooltip displays Trait Value in heatmap view');
	unhover_plot_cell(0, 2);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover in heatmap view');

	# =========================================================================
	# Print Field Map Action (Heatmap View)
	# =========================================================================
	test_print_field_map_ok('cass sink leaf|3-phosphoglyceric acid|ug/g|week 16|COMP:0000013');

	# =========================================================================
	# Heatmap PNG Image Download Action
	# =========================================================================
	test_download_heatmap_image_ok('cass sink leaf|3-phosphoglyceric acid|ug/g|week 16|COMP:0000013');

	# =========================================================================
	# Spatial Corrections Heatmap Views
	# =========================================================================
	# Verify Spatial Corrections optgroup and options exist
	$t->find_element_ok('//optgroup[@label="Spatial Corrections"]', 'xpath', 'Find Spatial Corrections optgroup');
	$t->find_element_ok('//optgroup[@label="Spatial Corrections"]/option[@value="' . $spatial_trait_id . ' (corrected)"]', 'xpath', 'Find corrected option');
	$t->find_element_ok('//optgroup[@label="Spatial Corrections"]/option[@value="' . $spatial_trait_id . ' (adjustment)"]', 'xpath', 'Find adjustment option');

	# Select (adjustment) view
	set_layout_view("$spatial_trait_id (adjustment)");
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(text(),"Low trait value") and contains(.,"(adjustment)")]', 'xpath', 'Verify legend displays adjustment view label');
	$t->find_element_ok('//div[@id="legend_list"]//div[contains(@style,"linear-gradient")]', 'xpath', 'Verify heatmap gradient bar in adjustment view');
	find_plot_cell_ok(0, 2, '#00008b');

	# Select (corrected) view
	set_layout_view("$spatial_trait_id (corrected)");
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(text(),"Low trait value") and contains(.,"(corrected)")]', 'xpath', 'Verify legend displays corrected view label');
	test_download_heatmap_image_ok('cass sink leaf|3-phosphoglyceric acid|ug/g|week 16|COMP:0000013 (corrected)');

	# Switch back to raw Assayed Trait view
	set_layout_view($spatial_trait_id);
	find_plot_cell_ok(0, 2, '#910d0d');

	# =========================================================================
	# Controls & Check Plots Panel
	# =========================================================================
	$t->find_element_ok('//button[contains(text(),"View Controls")]', 'xpath', 'Find View Controls button in heatmap view');
	$t->click_ok('//button[contains(text(),"View Controls")]', 'xpath', 'Click View Controls button');

	# Verify control dropdown is displayed
	$t->find_element_ok('//select[option[contains(text(),"checks and plot numbers")]]', 'xpath', 'Find control plots dropdown');

	# Select the control plot
	$t->click_option_ok('//select[option[contains(.,"checks and plot numbers")]]/option[contains(.,"CASS_6Genotypes_107")]', 'xpath', 'Select CASS_6Genotypes_107 control plot');

	# Verify relationship text
	$t->find_element_ok('//span[contains(.,"Plot: CASS_6Genotypes_107 contains Check: TMEB693")]', 'xpath', 'Verify control relationship text displayed');

	# Deselect control plot and verify relationship text clears
	$t->click_option_ok('//select[option[contains(text(),"checks and plot numbers")]]/option[@value=""]', 'xpath', 'Select default checks and plot numbers option');
	ok(!scalar(@{$t->driver->find_elements('//span[contains(text(),"contains Check:")]', 'xpath')}), 'Control relationship text is cleared');

	# Re-select and test Hide button
	$t->click_option_ok('//select[option[contains(.,"checks and plot numbers")]]/option[contains(.,"CASS_6Genotypes_107")]', 'xpath', 'Re-select CASS_6Genotypes_107 control plot');
	$t->find_element_ok('//span[contains(.,"Plot: CASS_6Genotypes_107 contains Check: TMEB693")]', 'xpath', 'Verify control relationship text displayed again');
	$t->click_ok('//button[contains(@class,"btn-default") and text()="Hide"]', 'xpath', 'Click Hide controls button');
	$t->find_element_ok('//button[contains(text(),"View Controls")]', 'xpath', 'Verify View Controls button reappears');
	ok(!scalar(@{$t->driver->find_elements('//select[option[contains(text(),"checks and plot numbers")]]', 'xpath')}), 'Control dropdown is hidden after clicking Hide');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
