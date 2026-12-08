=head1 DESCRIPTION

Coverage of the field map's axes: the north arrow, the row and column tick
values drawn on all four sides, and the optional secondary axis labels and
values. The final group checks that a plot's reported coordinates survive
inverting and rotating the grid, since those transform the display but not the
plot's own row and column.

The trial is created by this file and its spatial layout is then deleted through
the widget, which is what puts the map into the state these assertions describe:
with no uploaded row and column numbers the widget derives a provisional layout
from block numbers, giving the fixture's 19 plots a 7 column by 3 row grid.

The secondary axis and north arrow are display state held by the widget, so
nothing here is written to the database and the trial is left as created.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Axes_Trial', cassava_demo_layout('FM_AX_'));

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Delete Spatial Layout
	# =========================================================================
	# Gives the map its provisional block-based layout: no row or column numbers
	# are stored for the trial any more, so the widget derives them itself.
	$t->click_ok("delete_field_map_hm_link", "id", "Click Delete Spatial Layout");
	$t->accept_alert_ok("Confirm Delete Spatial Layout");
	$t->accept_alert_ok("Accept Field map deletion successful Dialog Box");

	# Reset fieldmap state
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# North Arrow Orientation Configuration
	# =========================================================================
	find_north_arrow_ok(0);

	set_north_arrow_angle(45);
	find_north_arrow_ok(45);

	set_north_arrow_angle(135);
	find_north_arrow_ok(135);

	set_north_arrow_angle(0);
	find_north_arrow_ok(0);

	# =========================================================================
	# Primary Axis Rendering
	# =========================================================================
	find_x_val_ok('1', 0, undef, 'top');
	find_x_val_ok('1', 0, 3, 'bottom');
	find_y_val_ok('3', 0, undef, 'left');
	find_y_val_ok('3', 0, 7, 'right');

	# =========================================================================
	# Secondary Axis Configuration & Rendering
	# =========================================================================
	set_secondary_axis('Test X Label', 'Test Y Label', 'tx1,tx2,tx3,tx4', 'ty1,ty2,ty3,ty4');

	find_sec_x_label_ok('Test X Label', 7, 3, 'top');
	find_sec_x_label_ok('Test X Label', 7, 3, 'bottom');
	find_sec_y_label_ok('Test Y Label', 7, 3, 'left');
	find_sec_y_label_ok('Test Y Label', 7, 3, 'right');

	find_sec_x_val_ok('tx1', 0, 3, 'top');
	find_sec_x_val_ok('tx1', 0, 3, 'bottom');
	find_sec_y_val_ok('ty3', 0, 7, 'left');
	find_sec_y_val_ok('ty3', 0, 7, 'right');

	# =========================================================================
	# Plot Details Coordinates
	# =========================================================================
	my $details_coordinates_xpath = '//div[contains(@class,"show")]//tr[td[contains(text(),"Coordinates")]]/td[2]';
	my $details_close_xpath = '//div[contains(@class,"show")]//button[contains(text(),"Close")]';

	# Normal plot coordinates
	click_plot_cell_ok(2, 1);
	$t->find_element_ok($details_coordinates_xpath . '[contains(text(),"3 / 2")]' , 'xpath', 'Verify plot FM_AX_203 has coordinates 3 / 2');
	$t->click_ok($details_close_xpath, 'xpath', 'Click Close button in details modal');

	# Plot coordinates after inverting rows and columns
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Check Invert Rows checkbox');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Check Invert Columns checkbox');
	click_plot_cell_ok(4, 1);
	$t->find_element_ok($details_coordinates_xpath . '[contains(text(),"3 / 2")]' , 'xpath', 'Verify plot FM_AX_203 still has coordinates 3 / 2 after inverting');
	$t->click_ok($details_close_xpath, 'xpath', 'Click Close button in details modal');

	# Plot coordinates after rotating
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Unheck Invert Rows checkbox');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Unheck Invert Columns checkbox');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	click_plot_cell_ok(1, 2);
	$t->find_element_ok($details_coordinates_xpath . '[contains(text(),"2 / 3")]' , 'xpath', 'Verify plot FM_AX_203 has new coordinates 2 / 3 after rotating');
	$t->click_ok($details_close_xpath, 'xpath', 'Click Close button in details modal');

	# Reset rotation
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
