=head1 DESCRIPTION

Coverage of editing a trial's spatial layout in the field map: rotating,
transposing and inverting the grid, toggling the border layers, changing the
grid dimensions, and downloading the layout as a CSV.

Every assertion here is about the display, so the cases are aware of the state
the previous case left: a rotation or a dimension change carries forward, and
several of the expectations below only hold because of it. The trial is created
by this file from cassava_demo_layout(), which gives three blocks of plots over
a 3 row by 7 column grid, so that starting state is known rather than inherited.

The layout settings are kept in each plot's additional-information blob rather
than in project properties, so the dimension changes below rewrite every plot
row. Nothing is submitted to the database, so the trial is left as created and
clean_up_db removes it.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use File::Slurp;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Layout_Edit_Trial', cassava_demo_layout('FM_LE_'));

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# The sections below annotate the grid with a secondary axis and assert on
	# its ticks, so it is configured here.
	set_secondary_axis('Test X Label', 'Test Y Label', 'tx1,tx2,tx3,tx4', 'ty1,ty2,ty3,ty4');

	# =========================================================================
	# Layout Transformations & Border Inset Layers
	# =========================================================================
	# Rotate layout 90 degrees clockwise
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	find_plot_label_ok('103', 0, 0);
	find_plot_label_ok('207', 1, 6);
	find_x_val_ok('1', 0, undef, 'top');
	find_y_val_ok('1', 0, undef, 'left');
	find_sec_x_val_ok('ty3', 2, 7, 'bottom');
	find_sec_y_val_ok('tx3', 2, 3, 'right');
	find_north_arrow_ok(90);

	# Rotate layout 180 degrees clockwise
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	find_plot_label_ok('103', 6, 0);
	find_x_val_ok('1', 6, undef, 'top');
	find_y_val_ok('1', 0, undef, 'left');
	find_sec_x_val_ok('tx1', 6, undef, 'top');
	find_sec_y_val_ok('ty1', 0, undef, 'left');
	find_north_arrow_ok(180);

	# Rotate layout 270 degrees clockwise
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	find_plot_label_ok('103', 2, 6);
	find_x_val_ok('1', 2, undef, 'top');
	find_y_val_ok('1', 6, undef, 'left');
	find_sec_x_val_ok('ty1', 2, undef, 'top');
	find_sec_y_val_ok('tx1', 6, undef, 'left');
	find_north_arrow_ok(270);

	# Rotate layout 360 (0) degrees clockwise
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	# Rotate layout back to 90 degrees clockwise for remainder of tests
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');

	# Transpose layout across diagonal axis
	$t->click_ok('//button[@title="Transpose Display"]', 'xpath', 'Click Transpose Display button');
	find_plot_label_ok('103', 6, 2);
	find_plot_label_ok('307', 0, 0);

	# Invert Rows
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Click Invert Rows checkbox');
	find_plot_label_ok('104', 5, 0);
	find_plot_label_ok('205', 2, 1);
	find_sec_y_val_ok('ty3', 2, 7, 'right');
	find_sec_x_val_ok('tx4', 3, 3, 'bottom');
	find_north_arrow_ok(180);

	# Toggle top, left, and bottom border layers
	$t->click_ok('//label[contains(text(),"Top")]/input', 'xpath', 'Click Top checkbox');
	find_plot_cell_ok(1, 0, $border_fill);
	find_x_val_ok('1', 6, undef, 'top');
	find_y_val_ok('1', 1, undef, 'left');
	find_sec_x_val_ok('tx1', 6, undef, 'top');
	find_sec_y_val_ok('ty1', 1, undef, 'left');

	$t->click_ok('//label[contains(text(),"Left")]/input', 'xpath', 'Click Left checkbox');
	find_plot_cell_ok(0, 1, $border_fill);
	find_x_val_ok('1', 7, undef, 'top');
	find_sec_x_val_ok('tx1', 7, undef, 'top');

	$t->click_ok('//label[contains(text(),"Bottom")]/input', 'xpath', 'Click Bottom checkbox');
	find_plot_cell_ok(1, 4, $border_fill);
	find_y_val_ok('1', 1, undef, 'left');
	find_sec_y_val_ok('ty1', 1, undef, 'left');
	$t->click_ok('//label[contains(text(),"Bottom")]/input', 'xpath', 'Click Bottom checkbox');

	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//label[contains(text(),"Right")]/input', 'xpath', 'Click Right checkbox');
	find_plot_cell_ok(4, 6, $border_fill);
	find_x_val_ok('1', 1, undef, 'top');
	find_sec_x_val_ok('ty3', 3, undef, 'top');

	# Normal Rows, Invert Columns
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Uncheck Invert Rows checkbox');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Check Invert Columns checkbox');
	find_plot_cell_ok(0, 1, $border_fill);
	find_plot_cell_ok(1, 0, $border_fill);
	find_plot_label_ok('103', 3, 7);
	find_x_val_ok('1', 3, undef, 'top');
	find_y_val_ok('1', 7, undef, 'left');

	# Go Back to Inverted Rows only for remainder of tests
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Uncheck Invert Columns checkbox');
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Check Invert Rows checkbox');

	# =========================================================================
	# Dimension Adjustments & Grid Layout Recalculation
	# =========================================================================
	# Test canceling the Change Dimensions modal
	$t->click_ok('//button[@title="Change Dimensions"]', 'xpath', 'Click Change Dimensions button to test cancel');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(text(),"Change Layout Dimensions")]', 'xpath', 'Change Layout Dimensions modal is open');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Cancel")]', 'xpath', 'Click Cancel button in Change Dimensions modal');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h4[contains(text(),"Change Layout Dimensions")]', 'xpath')}), 'Change Layout Dimensions modal is closed');

	# Test invalid dimensions error handling (rows * cols < total plots)
	my $preserve_gaps_xpath = '//label[contains(text(),"Preserve gaps between plots")]/input';
	$t->click_ok('//button[@title="Change Dimensions"]', 'xpath', 'Click Change Dimensions button to test invalid dimensions');
	$t->send_keys_ok('//label[contains(text(),"Columns")]/following-sibling::input', 'xpath', '2', 'Set Columns input to 2 (invalid)', clear => 1);
	$t->send_keys_ok('//label[contains(text(),"Rows")]/following-sibling::input', 'xpath', '2', 'Set Rows input to 2 (invalid)', clear => 1);
	my $preserve_gaps_elem = $t->driver->find_element($preserve_gaps_xpath, 'xpath');
	$t->click_ok($preserve_gaps_xpath, 'xpath', 'Uncheck Preserve Gaps') if $preserve_gaps_elem->is_selected();
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Apply")]', 'xpath', 'Click Apply button with invalid dimensions');
	my $invalid_dim_alert = $t->get_alert_text();
	is($invalid_dim_alert, "Those are not valid dimensions.\nPlease select dimensions that can accommodate your current plots.", 'Verify alert text for invalid dimensions');
	$t->accept_alert_ok('Accept invalid dimensions alert');

	# Test invalid dimensions when keeping plot locations and trying to reduce dimensions
	$t->click_ok('//button[@title="Change Dimensions"]', 'xpath', 'Click Change Dimensions button to test invalid reduction');
	$t->send_keys_ok('//label[contains(text(),"Columns")]/following-sibling::input', 'xpath', '2', 'Set Columns input to 2 (invalid)', clear => 1);
	$t->send_keys_ok('//label[contains(text(),"Rows")]/following-sibling::input', 'xpath', '2', 'Set Rows input to 2 (invalid)', clear => 1);
	my $preserve_gaps_elem = $t->driver->find_element($preserve_gaps_xpath, 'xpath');
	$t->click_ok($preserve_gaps_xpath, 'xpath', 'Check Preserve Gaps') unless $preserve_gaps_elem->is_selected();
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Apply")]', 'xpath', 'Click Apply button with invalid dimensions');
	my $invalid_dim_alert = $t->get_alert_text();
	is($invalid_dim_alert, "You cannot reduce dimensions if you want to preserve gaps.\nPlease select dimensions that can accommodate your current plots.", 'Verify alert text for invalid dimension reduction');
	$t->accept_alert_ok('Accept invalid dimensions alert');

	# Verify grid layout was unchanged by the invalid dimensions attempt
	find_plot_cell_ok(4, 6, $border_fill);
	find_sec_x_val_ok('ty3', 3, undef, 'top');

	# Change dimensions allowing plots to move to new locations
	set_dimensions(4, 7, undef, 0);
	find_plot_label_ok('301', 4, 4);
	find_plot_label_ok('307', 3, 5);
	find_north_arrow_ok(90);

	# Test changing dimensions, keeping plots in original locations
	set_dimensions(6, 10, undef, 1);
	find_plot_label_ok('301', 4, 4);
	find_plot_label_ok('307', 3, 5);
	# Set dimensions to expected values for rest of tests
	set_dimensions(4, 7, undef, 0);

	# =========================================================================
	# Spatial Layout CSV Export Customization
	# =========================================================================
	# Verify opening and closing modal via toolbar button
	$t->click_ok('//button[@title="Download Spatial Layout (CSV)"]', 'xpath', 'Click Download Spatial Layout toolbar button to test open/close');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Download Spatial Layout Customizer")]', 'xpath', 'Download Spatial Layout Customizer modal is open');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Click Close button in Download CSV modal');
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h4[contains(text(),"Download Spatial Layout Customizer")]', 'xpath')}), 'Download CSV modal is closed after clicking Close');

	# The tests below download the same layout with different column selections.
	# The expected CSV is generated from the trial rather than committed as a
	# fixture, so it does not encode this database's stock ids.
	my $expected_csv_path = "/tmp/Trial_${trial_id}_spatial_layout_expected.csv";

	# The dimension changes above renumbered every plot serpentine over the new
	# 4 column by 7 row bounds, and that recalculation is never submitted, so the
	# layout in the database still holds the original coordinates. Recompute the
	# displayed positions instead of reading them back.
	my %layout_state = (
		trial_id    => $trial_id,
		rows        => 7,
		cols        => 4,
		recalculate => 1,
		invert_rows => 1,
		top_border  => 1, left_border => 1, right_border => 1, bottom_border => 0,
	);

	# Test CSV download with specific subset of metadata columns
	write_file($expected_csv_path,
		expected_layout_csv($f, %layout_state, columns => ['Accession Name', 'Plot Number', 'Family']));
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path,
		['Accession Name', 'Plot Number', 'Family']
	);

	# Test CSV download with all metadata columns enabled
	write_file($expected_csv_path,
		expected_layout_csv($f, %layout_state, columns =>
			['Accession Name', 'Plot Name', 'Plot ID', 'Plot Number', 'Family', 'Cross', 'Seedlot Name']));
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path
	);

});

$t->driver->quit();
$f->clean_up_db();
done_testing();
