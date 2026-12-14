=head1 DESCRIPTION

Coverage of uploading a spatial layout: the trial's plots are given new row and
column numbers by spreadsheet, and the field map is then checked to be drawing
the uploaded geometry.

Both cases upload the same shape - three blocks over three rows, seven columns -
at a different origin: rows and columns starting at 2, then starting at negative
numbers. The second case is the point of the first: the widget has to work with
coordinates that are not 1-based and not even positive, so the axis tick values
follow the uploaded numbers rather than the plot count.

The trial is created by this file from cassava_demo_layout(), which fixes the
plot numbering the upload file is built from, so the expected axis values and
the expected layout CSV are known here rather than inherited.

The upload file is written into the directory the browser reads uploads from;
the two look like different paths because the same host directory is mounted
into each container under its own name.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use File::Slurp;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Spatial_Upload_Trial', cassava_demo_layout('FM_SU_'));

reset_trial_layout_state($f, $trial_id);

# Same host directory, mounted under a different path in each container.
my $upload_dir = '/home/seluser/Downloads';

my $expected_csv_path = "/tmp/Trial_${trial_id}_spatial_layout_expected.csv";

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Spatial Layout with Rows and Columns Starting Above 1
	# =========================================================================
	my $layout_upload_csv = (
		'plot_name,row_number,col_number
		FM_SU_103,2,2
		FM_SU_104,2,3
		FM_SU_105,2,4
		FM_SU_106,2,5
		FM_SU_107,2,6
		FM_SU_201,3,2
		FM_SU_202,3,3
		FM_SU_203,3,4
		FM_SU_204,3,5
		FM_SU_205,3,6
		FM_SU_206,3,7
		FM_SU_207,3,8
		FM_SU_301,4,2
		FM_SU_302,4,3
		FM_SU_303,4,4
		FM_SU_304,4,5
		FM_SU_305,4,6
		FM_SU_306,4,7
		FM_SU_307,4,8
		' =~ s/^[\t]+//mgr
	);
	my $filename = 'spatial_layout_upload_positive.csv';
	my $breedbase_layout_file_path = "/selenium/downloads/$filename";
	open(FH, '>', $breedbase_layout_file_path ) or die $!;
	print FH $layout_upload_csv;
	close(FH);

	# Upload the spatial layout file
	my $selenium_layout_file_path = "$upload_dir/$filename";
	$t->click_ok('heatmap_upload_trial_coords_link', 'id', 'Click Upload Spatial Layout');
	$t->send_keys_ok('trial_coordinates_uploaded_file', 'id', $selenium_layout_file_path, 'Select Spatial Layout File Path');
	$t->click_ok("upload_trial_coords_ok_button", "id", 'Submit Spatial Layout Upload');
	$t->click_ok("trial_coord_upload_success_dialog_message_cancel", "id", "Close Success Message");
	$t->wait_for_network_idle();

	# Refresh page
	reload_trial_fieldmap($trial_id);

	# Check axis coordinates
	find_plot_label_ok('103', 0, 2);
	find_plot_label_ok('307', 6, 0);
	find_x_val_ok('2', 0, 0, 'top');
	find_x_val_ok('8', 6, 3, 'bottom');
	find_y_val_ok('2', 2, 0, 'left');
	find_y_val_ok('4', 0, 7, 'right');

	# Download spatial layout
	my $expected_csv = (
		'Rows/Columns,2,3,4,5,6,7,8
		4,"301","302","303","304","305","306","307"
		3,"201","202","203","204","205","206","207"
		2,"103","104","105","106","107","",""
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
	# Spatial Layout with Rows and Columns Starting Below 0
	# =========================================================================
	$layout_upload_csv = (
		'plot_name,row_number,col_number
		FM_SU_103,-1,-2
		FM_SU_104,-1,-1
		FM_SU_105,-1,0
		FM_SU_106,-1,1
		FM_SU_107,-1,2
		FM_SU_201,0,-2
		FM_SU_202,0,-1
		FM_SU_203,0,0
		FM_SU_204,0,1
		FM_SU_205,0,2
		FM_SU_206,0,3
		FM_SU_207,0,4
		FM_SU_301,1,-2
		FM_SU_302,1,-1
		FM_SU_303,1,0
		FM_SU_304,1,1
		FM_SU_305,1,2
		FM_SU_306,1,3
		FM_SU_307,1,4
		' =~ s/^[\t]+//mgr
	);
	$filename = 'spatial_layout_upload_negative.csv';
	$breedbase_layout_file_path = "/selenium/downloads/$filename";
	open(FH, '>', $breedbase_layout_file_path ) or die $!;
	print FH $layout_upload_csv;
	close(FH);

	# Upload the spatial layout file
	$selenium_layout_file_path = "$upload_dir/$filename";
	$t->click_ok('heatmap_upload_trial_coords_link', 'id', 'Click Upload Spatial Layout');
	$t->send_keys_ok('trial_coordinates_uploaded_file', 'id', $selenium_layout_file_path, 'Select Negative Spatial Layout File Path');
	$t->click_ok("upload_trial_coords_ok_button", "id", 'Submit Negative Spatial Layout Upload');
	$t->click_ok("trial_coord_upload_success_dialog_message_cancel", "id", "Close Success Message");
	$t->wait_for_network_idle();

	# Refresh page
	reload_trial_fieldmap($trial_id);

	# Check axis coordinates
	find_plot_label_ok('103', 0, 2);
	find_plot_label_ok('307', 6, 0);
	find_x_val_ok('-2', 0, 0, 'top');
	find_x_val_ok('0', 2, 0, 'top');
	find_x_val_ok('4', 6, 3, 'bottom');
	find_y_val_ok('-1', 2, 0, 'left');
	find_y_val_ok('0', 1, 0, 'left');
	find_y_val_ok('1', 0, 7, 'right');

	# Download spatial layout
	$expected_csv = (
		'Rows/Columns,-2,-1,0,1,2,3,4
		1,"301","302","303","304","305","306","307"
		0,"201","202","203","204","205","206","207"
		-1,"103","104","105","106","107","",""
		' =~ s/^[\t]+//mgr
	);
	write_file($expected_csv_path, $expected_csv);
	download_spatial_layout_ok(
		"Trial_${trial_id}_spatial_layout.csv",
		$expected_csv_path,
		['Plot Number']
	);
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
