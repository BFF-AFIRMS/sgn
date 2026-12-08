=head1 DESCRIPTION

Coverage of the phenotype heatmap views: an assayed trait, the spatially
corrected and adjustment views, the controls/check plots panel, the print and
PNG download actions, and the heatmap hover tooltip.

The trial, its phenotype values and its spatial adjustments are all created by
this file, so nothing here depends on the fixture trial or on which other file
ran before it. The phenotype values are the ones the fixture's cassava trial
carries for this trait: the heatmap colours are computed from the minimum,
maximum and skewness of the whole distribution, so reproducing the values
reproduces the colours the assertions below expect.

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

my $trial_id = create_trial_from_plots('FM_Heatmap_Trial', cassava_demo_layout('FM_HT_'));

my %phenotype_values = (
	'FM_HT_103' => 601.518,
	'FM_HT_104' => 221.6135,
	'FM_HT_105' => 662.087,
	'FM_HT_106' => 612.37,
	'FM_HT_107' => 198.089,
	'FM_HT_202' => 250.228,
	'FM_HT_203' => 245.679,
	'FM_HT_204' => 235.825,
	'FM_HT_205' => 415.062,
	'FM_HT_206' => 548.4595,
	'FM_HT_207' => 222.631,
	'FM_HT_302' => 59.3506333333333,
	'FM_HT_303' => 190.42435,
	'FM_HT_304' => 347.7355,
	'FM_HT_305' => 404.4815,
	'FM_HT_306' => 38.8447,
	'FM_HT_307' => 99.79065,
);

my $spatial_trait_id = add_trial_phenotypes($f, $trial_id,
	'cass sink leaf|3-phosphoglyceric acid|ug/g|week 16', \%phenotype_values);

# The (adjustment) view plots the adjustment itself, so one plot is given a
# negative adjustment to make the view span -5 to 5 and reach the dark blue end
# of the gradient.
my %adjustments = map { $_ => 5.0 } keys %phenotype_values;
$adjustments{'FM_HT_103'} = -5.0;
set_trial_spatial_adjustments($f, $trial_id, $spatial_trait_id, \%adjustments);

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {
	reload_trial_fieldmap($trial_id);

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
	$t->click_option_ok('//select[option[contains(.,"checks and plot numbers")]]/option[contains(.,"FM_HT_107")]', 'xpath', 'Select FM_HT_107 control plot');

	# Verify relationship text
	$t->find_element_ok('//span[contains(.,"Plot: FM_HT_107 contains Check: TMEB693")]', 'xpath', 'Verify control relationship text displayed');

	# Deselect control plot and verify relationship text clears
	$t->click_option_ok('//select[option[contains(text(),"checks and plot numbers")]]/option[@value=""]', 'xpath', 'Select default checks and plot numbers option');
	ok(!scalar(@{$t->driver->find_elements('//span[contains(text(),"contains Check:")]', 'xpath')}), 'Control relationship text is cleared');

	# Re-select and test Hide button
	$t->click_option_ok('//select[option[contains(.,"checks and plot numbers")]]/option[contains(.,"FM_HT_107")]', 'xpath', 'Re-select FM_HT_107 control plot');
	$t->find_element_ok('//span[contains(.,"Plot: FM_HT_107 contains Check: TMEB693")]', 'xpath', 'Verify control relationship text displayed again');
	$t->click_ok('//button[contains(@class,"btn-default") and text()="Hide"]', 'xpath', 'Click Hide controls button');
	$t->find_element_ok('//button[contains(text(),"View Controls")]', 'xpath', 'Verify View Controls button reappears');
	ok(!scalar(@{$t->driver->find_elements('//select[option[contains(text(),"checks and plot numbers")]]', 'xpath')}), 'Control dropdown is hidden after clicking Hide');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
