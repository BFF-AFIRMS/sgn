=head1 DESCRIPTION

Coverage of the field map rendering surface: the initial load, zoom and pan
controls, the field layout hover tooltip, and the Color By / Label By options.

No layout is submitted, so nothing here depends on the layout the widget saves.
To make the assertions about the widget's defaults hold regardless of which
other field map file ran before it, the file first resets trial 165's stored
state: reset_trial_layout_state() clears the display options kept in each plot's
additional info and deletes the layout project properties, and
setup_fieldmap_fixture() replaces the trial's spatial adjustments. Both helpers
replace the rows they own rather than adding to them, so the state this file
starts from is the same on a clean database and on one an earlier run already
touched.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

setup_fieldmap_fixture($f);
reset_trial_layout_state($f, 165);

$t->while_logged_in_as("curator", sub {
	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	$t->get_ok('/breeders/trial/165', 'Navigate to trial page');

	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG');
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(normalize-space(),"Checks")]', 'xpath', 'Find Checks item in legend');
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(normalize-space(),"Checks")]//span[contains(@class,"tw:bg-[#6a5acd]")]', 'xpath', 'Find purple swatch for Checks in legend');
	ok(!scalar(@{$t->driver->find_elements('//button[contains(text(),"Download Heatmap Image")]', 'xpath')}), 'Download Heatmap Image button is not visible in Field Layout view');

	# =========================================================================
	# Zoom & Pan Controls (Buttons, Mouse Wheel, Mouse Drag)
	# =========================================================================
	my $tf = get_svg_transform();
	is($tf->{zoom}, 1, 'Initial zoom is 1');
	is($tf->{x}, 0, 'Initial pan X is 0');
	is($tf->{y}, 0, 'Initial pan Y is 0');

	# Test Zoom In button (scale by 1.2x each click)
	$t->click_ok('//button[@title="Zoom In"]', 'xpath', 'Click Zoom In button');
	$tf = get_svg_transform();
	cmp_ok(abs($tf->{zoom} - 1.2), '<', 0.05, 'Zoom level is ~1.2 after Zoom In');

	$t->click_ok('//button[@title="Zoom In"]', 'xpath', 'Click Zoom In button again');
	$tf = get_svg_transform();
	cmp_ok(abs($tf->{zoom} - 1.44), '<', 0.05, 'Zoom level is ~1.44 after second Zoom In');

	# Test Zoom Out button (scale down by 1.2x)
	$t->click_ok('//button[@title="Zoom Out"]', 'xpath', 'Click Zoom Out button');
	$tf = get_svg_transform();
	cmp_ok(abs($tf->{zoom} - 1.2), '<', 0.05, 'Zoom level is ~1.2 after Zoom Out');

	# Test Reset View button
	$t->click_ok('//button[@title="Reset View"]', 'xpath', 'Click Reset View button');
	$tf = get_svg_transform();
	is($tf->{zoom}, 1, 'Zoom reset to 1');
	is($tf->{x}, 0, 'Pan X reset to 0');
	is($tf->{y}, 0, 'Pan Y reset to 0');

	# Test mouse wheel zooming (negative deltaY zooms in, positive zooms out)
	mouse_wheel_zoom(-100);
	$tf = get_svg_transform();
	cmp_ok(abs($tf->{zoom} - 1.1), '<', 0.05, 'Zoom level is ~1.1 after wheel zoom in');

	mouse_wheel_zoom(100);
	$tf = get_svg_transform();
	cmp_ok(abs($tf->{zoom} - 1.0), '<', 0.05, 'Zoom level is ~1.0 after wheel zoom out');

	$t->click_ok('//button[@title="Reset View"]', 'xpath', 'Click Reset View button after wheel zoom');
	$tf = get_svg_transform();
	is($tf->{zoom}, 1, 'Zoom reset to 1 after wheel zoom');
	is($tf->{x}, 0, 'Pan X reset to 0 after wheel zoom');
	is($tf->{y}, 0, 'Pan Y reset to 0 after wheel zoom');

	# Test mouse click-and-drag panning
	drag_svg(60, 40);
	$tf = get_svg_transform();
	cmp_ok(abs($tf->{x} - 60), '<', 2, 'Pan X moved by ~60px after drag');
	cmp_ok(abs($tf->{y} - 40), '<', 2, 'Pan Y moved by ~40px after drag');

	$t->click_ok('//button[@title="Reset View"]', 'xpath', 'Click Reset View button after drag');
	$tf = get_svg_transform();
	is($tf->{zoom}, 1, 'Zoom reset to 1 after drag');
	is($tf->{x}, 0, 'Pan X reset to 0 after drag');
	is($tf->{y}, 0, 'Pan Y reset to 0 after drag');

	# =========================================================================
	# Interactive Hover Tooltip (Field Layout View)
	# =========================================================================
	hover_plot_cell(0, 2);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]', 'xpath', 'Tooltip is visible on plot hover');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plot Name:")]/parent::div[contains(.,"CASS_6Genotypes_103")]', 'xpath', 'Tooltip displays Plot Name');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plot Number:")]/parent::div[contains(.,"103")]', 'xpath', 'Tooltip displays Plot Number');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Block Number:")]/parent::div[contains(.,"1")]', 'xpath', 'Tooltip displays Block Number');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Rep Number:")]/parent::div[contains(.,"1")]', 'xpath', 'Tooltip displays Rep Number');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Accession Name:")]/parent::div[contains(.,"IITA-TMS-IBA980581")]', 'xpath', 'Tooltip displays Accession Name');

	# Hover over check plot and verify updated tooltip contents
	hover_plot_cell(4, 2);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plot Name:")]/parent::div[contains(.,"CASS_6Genotypes_107")]', 'xpath', 'Tooltip displays check Plot Name');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Plot Number:")]/parent::div[contains(.,"107")]', 'xpath', 'Tooltip displays check Plot Number');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Accession Name:")]/parent::div[contains(.,"TMEB693")]', 'xpath', 'Tooltip displays check Accession Name');

	# Unhover dismisses tooltip
	unhover_plot_cell(4, 2);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover');

	# =========================================================================
	# Plot Cell Coloring ("Color By" Options)
	# =========================================================================
	find_plot_cell_ok(0, 2);
	find_plot_cell_ok(6, 0);

	# Default parity coloring (even block vs odd block fills)
	find_plot_cell_ok(0, 2, $odd_block_fill);
	find_plot_cell_ok(0, 1, $even_block_fill);
	find_plot_cell_ok(0, 0, $odd_block_fill);
	find_plot_cell_ok(4, 2, $check_fill);

	# Color by Block
	set_color_by('block');
	find_plot_cell_ok(0, 2, $palette[0]);
	find_plot_cell_ok(1, 2, $palette[0]);
	find_plot_cell_ok(0, 1, $palette[1]);
	find_plot_cell_ok(0, 0, $palette[2]);
	find_plot_cell_ok(4, 2, $check_fill);

	# Color by Germplasm (Accession)
	set_color_by('germplasm');
	find_plot_cell_ok(0, 2, $palette[4]);
	find_plot_cell_ok(1, 2, $palette[3]);
	find_plot_cell_ok(2, 2, $palette[2]);
	find_plot_cell_ok(3, 2, $palette[1]);
	find_plot_cell_ok(0, 1, $palette[0]);
	find_plot_cell_ok(4, 2, $check_fill);

	# Color by Family Name & Cross Name (falls back to even_block_fill when not set)
	set_color_by('family_name');
	find_plot_cell_ok(0, 2, $even_block_fill);

	set_color_by('cross_name');
	find_plot_cell_ok(0, 2, $even_block_fill);

	# Reset back to Parity
	set_color_by('parity');
	find_plot_cell_ok(0, 2, $odd_block_fill);
	find_plot_cell_ok(0, 1, $even_block_fill);

	# =========================================================================
	# Plot Cell Labeling ("Label By" Options & Font Size)
	# =========================================================================
	# Label by Germplasm (Accession) with staggered vertical text positioning
	set_label_by('germplasm');
	set_label_size(14);
	find_plot_label_ok('IITA-TMS-IBA980581', 0, 2, font_size => 14, staggered => 1);
	find_plot_label_ok('IITA-TMS-IBA980002', 1, 2, font_size => 14, staggered => 1);
	find_plot_label_ok('IITA-TMS-IBA30572', 2, 2, font_size => 14, staggered => 1);
	find_plot_label_ok('BLANK', 0, 1, font_size => 14, staggered => 1);

	# Label by Block
	set_label_by('block');
	find_plot_label_ok('1', 0, 2, font_size => 14);
	find_plot_label_ok('2', 0, 1, font_size => 14);
	find_plot_label_ok('3', 0, 0, font_size => 14);

	# Label by Family Name & Cross Name (verify no inappropriate labels rendered)
	set_label_by('family_name');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="IITA-TMS-IBA980581"]', 'xpath')}), 'No accession labels found when labeled by family');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="101"]', 'xpath')}), 'No plot number labels found when labeled by family');

	set_label_by('cross_name');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="IITA-TMS-IBA980581"]', 'xpath')}), 'No accession labels found when labeled by cross');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="101"]', 'xpath')}), 'No plot number labels found when labeled by cross');

	# Reset back to Plot Number labeling
	set_label_size(10);
	set_label_by('plot_number');
	find_plot_label_ok('103', 0, 2);
	find_plot_label_ok('201', 0, 1);
	find_plot_label_ok('301', 0, 0);
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
