=head1 DESCRIPTION

Coverage of the two download actions on the field map toolbar: the plot order
file and the spatial layout CSV.

Both are rendered from the trial's layout, so the trial is created by this file
from cassava_demo_layout() and its geometry is known rather than inherited: three
blocks over a 3 row by 7 column grid, with two empty cells at the end of the
first row. Every expectation below is a plot number, which the plot name prefix
does not change.

The traversal order, borders and gaps in the plot order file, and the orientation
of the spatial layout CSV, come from the layout settings each case sets first,
so nothing here depends on state an earlier file left behind.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use File::Slurp;

use Selenium::Waiter qw(wait_until);

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Downloads_Trial', cassava_demo_layout('FM_DL_'));

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Download Plot Order
	# =========================================================================
	# Confirm and submit layout
	$t->click_ok('//button[contains(text(),"Submit Layout Changes")]', 'xpath', 'Click Submit Layout Changes button');
	$t->accept_alert_ok('Accept layout submission confirmation prompt');
	$t->accept_alert_ok('Accept layout submission success alert');
	$t->wait_for_network_idle();

	# Refresh page to access new options now with submit layout
	reload_trial_fieldmap($trial_id);

	# Inverted Rows and Columns + Top and Left Borders + Starting Corner = Bottom Left
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Enable Invert Rows checkbox');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Enable Invert Columns checkbox');
	$t->click_ok('//label[contains(text(),"Top")]/input', 'xpath', 'Enable Top Border checkbox');
	$t->click_ok('//label[contains(text(),"Left")]/input', 'xpath', 'Enable Left Border checkbox');
	$t->click_ok('//label[contains(text(),"Include Borders")]/input', 'xpath', "Enable Include Borders for Download Plot Order");
	$t->click_ok('//label[contains(text(),"Include Gaps")]/input', 'xpath', "Enable Include Gaps for Download Plot Order");
	$t->click_ok('//label[contains(text(),"Starting Corner")]/following-sibling::select[1]/option[@value="bottom_left"]', 'xpath', "Select Starting Corner Bottom Left");
	my $plot_order_file_path = "$download_dir/planting_order_${trial_id}.csv";
	if (-e $plot_order_file_path) {
		unlink $plot_order_file_path or die "Could not delete existing file '$plot_order_file_path': $!";
	}
	$t->click_ok('//button[contains(text(),"Generate & Download File")]', 'xpath', "Click Generate and Download File");
	ok((wait_until {-e $plot_order_file_path;} timeout => 15, interval => 1), "Wait for file '$plot_order_file_path' to be downloaded");

	# Check expected values
	my $plot_order_content = read_file($plot_order_file_path);
	like($plot_order_content, qr/1,border,,,,,,,,3,8,,,/, "Left Border Exists in Row 3, Column 8");
	like($plot_order_content, qr/18,gap,,,,,,,,1,7,,,/, "Gap Exists in Row 1, Column 7");
	like($plot_order_content, qr/19,gap,,,,,,,,1,6,,,/, "Gap Exists in Row 1, Column 6");
	like($plot_order_content, qr/25,border,,,,,,,,0,8,,,/, "Top and Left Border Exists in Row 0, Column 8");
	like($plot_order_content, qr/32,border,,,,,,,,0,1,,,/, "Top Border Exists in Row 0, Column 0");

	# Non-Inverted Rows and Columns + Starting Corner = Top Right
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Disable Invert Rows checkbox');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Disable Invert Columns checkbox');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//label[contains(text(),"Starting Corner")]/following-sibling::select[1]/option[@value="top_right"]', 'xpath', "Select Starting Corner Top Right");
	$plot_order_file_path = "$download_dir/planting_order_${trial_id}.csv";
	if (-e $plot_order_file_path) {
		unlink $plot_order_file_path or die "Could not delete existing file '$plot_order_file_path': $!";
	}
	$t->click_ok('//button[contains(text(),"Generate & Download File")]', 'xpath', "Click Generate and Download File");
	ok((wait_until {-e $plot_order_file_path;} timeout => 15, interval => 1), "Wait for file '$plot_order_file_path' to be downloaded");

	# Check expected values
	$plot_order_content = read_file($plot_order_file_path);
	like($plot_order_content, qr/1,border,,,,,,,,4,7,,,/, "Top Border Exists in Row 4, Column 7");
	like($plot_order_content, qr/8,border,,,,,,,,4,0,,,/, "Top and Left Border Exists in Row 4, Column 0");
	like($plot_order_content, qr/25,gap,,,,,,,,1,7,,,/, "Gap Exists in Row 1, Column 7");
	like($plot_order_content, qr/26,gap,,,,,,,,1,6,,,/, "Gap Exists in Row 1, Column 6");
	like($plot_order_content, qr/32,border,,,,,,,,1,0,,,/, "Left Border Exists in Row 1, Column 0");

	# Reset fieldmap state
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Download Spatial Layout
	# =========================================================================
	# Double rotate (x and y axis labels both in a reversed state)
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	my $expected_csv_path = "/tmp/Trial_${trial_id}_spatial_layout_expected.csv";
	my $expected_csv = (
		'Rows/Columns,7,6,5,4,3,2,1
		1,"","","107","106","105","104","103"
		2,"207","206","205","204","203","202","201"
		3,"307","306","305","304","303","302","301"
		' =~ s/^[\t]+//mgr
	);
	write_file($expected_csv_path, $expected_csv);
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path,
		['Plot Number']
	);

	# 1 Rotate + Invert Columns and Rows
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//label[contains(text(),"Invert Rows")]/input', 'xpath', 'Disable Invert Rows checkbox');
	$t->click_ok('//label[contains(text(),"Invert Columns")]/input', 'xpath', 'Disable Invert Columns checkbox');
	$expected_csv = (
		'Rows/Columns,1,2,3
		1,"103","201","301"
		2,"104","202","302"
		3,"105","203","303"
		4,"106","204","304"
		5,"107","205","305"
		6,"","206","306"
		7,"","207","307"
		' =~ s/^[\t]+//mgr
	);
	write_file($expected_csv_path, $expected_csv);
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path,
		['Plot Number']
	);

	# Reset fieldmap state
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Download Spatial Layout with Borders
	# =========================================================================

	# Top and Left Border
	$t->click_ok('//label[contains(text(),"Top")]/input', 'xpath', 'Enable Top Border checkbox');
	$t->click_ok('//label[contains(text(),"Left")]/input', 'xpath', 'Enable Left Border checkbox');
	$expected_csv = (
		'Rows/Columns,,1,2,3,4,5,6,7
		,"Border","Border","Border","Border","Border","Border","Border","Border"
		3,"Border","301","302","303","304","305","306","307"
		2,"Border","201","202","203","204","205","206","207"
		1,"Border","103","104","105","106","107","",""
		' =~ s/^[\t]+//mgr
	);
	write_file($expected_csv_path, $expected_csv);
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path,
		['Plot Number'],
		undef,
		"Border"
	);

	# Left, Right, Bottom Border + 2 Rotations, + Border Label as Empty Cell ("")
	$t->click_ok('//label[contains(text(),"Top")]/input', 'xpath', 'Disable Top Border checkbox');
	$t->click_ok('//label[contains(text(),"Bottom")]/input', 'xpath', 'Enable Bottom Border checkbox');
	$t->click_ok('//label[contains(text(),"Right")]/input', 'xpath', 'Enable Right Border checkbox');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$t->click_ok('//button[@title="Rotate"]', 'xpath', 'Click Rotate button');
	$expected_csv = (
		'Rows/Columns,,7,6,5,4,3,2,1,
		1,"","","","107","106","105","104","103",""
		2,"","207","206","205","204","203","202","201",""
		3,"","307","306","305","304","303","302","301",""
		,"","","","","","","","",""
		' =~ s/^[\t]+//mgr
	);
	write_file($expected_csv_path, $expected_csv);
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path,
		['Plot Number'],
		undef,
		"empty"
	);
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
