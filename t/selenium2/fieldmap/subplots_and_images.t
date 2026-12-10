=head1 DESCRIPTION

Coverage of the two things the plot details modal shows beyond a plot's own
fields: the subplot and plant hierarchy rendered as a coordinate grid, and the
images attached to a plot, which the map marks with a camera badge.

The trial is created by this file and the subplots and plants are added through
the trial design section, so the structure asserted here is this file's own
rather than whatever an earlier file left on the fixture trial. The image is
uploaded through the trial images section, so it also exercises the
verify/store/download path end to end.

Both checks target plot FM_SI_103, which sits at grid cell (0, 2) for the demo
layout as rendered with no borders and no inverting.

Everything created here is new data in a trial of this file's own, so
clean_up_db removes it.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use File::Copy;

use Selenium::Waiter qw(wait_until);
use Try::Tiny;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

my $trial_id = create_trial_from_plots('FM_Subplots_Images_Trial', cassava_demo_layout('FM_SI_'));

reset_trial_layout_state($f, $trial_id);

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# Navigation & Initial Field Map Loading
	# =========================================================================
	reload_trial_fieldmap($trial_id);

	# =========================================================================
	# Details Modal with Subplots
	# =========================================================================
	# Configure trial with subplots (1 subplot per plot)
	$t->click_ok('trial_design_section_onswitch', 'id', 'Open trial design section');
	$t->find_element_ok('//table[@id="trial_controls_table"]//thead//tr//th[contains(text(),"Attribute")]', 'xpath', 'Wait until Attribute column header is in trial design table');
	$t->click_ok('trial_subplots_onswitch', 'id', 'Open subplots section');
	$t->click_ok('create_subplot_entries_button', 'id', 'Click Add subplot entries button');
	$t->send_keys_ok('add_subplots_per_plot_num', 'id', '1', 'Set number of subplots per plot to 1');
	$t->click_ok('add_subplots_save_button', 'id', 'Click Save button to create subplots');
	$t->accept_alert_ok('Accept alert after creating subplots');

	# Full reload here, give the page some time to fire off its requests
	sleep(3);
	$t->wait_for_network_idle();

	# Configure subplots with plants (3 rows x 3 columns = 9 plants per subplot)
	$t->click_ok('trial_design_section_onswitch', 'id', 'Re-open trial design section');
	$t->find_element_ok('//table[@id="trial_controls_table"]//thead//tr//th[contains(text(),"Attribute")]', 'xpath', 'Wait until Attribute column header is in trial design table');
	$t->click_ok('trial_plants_onswitch', 'id', 'Open plants section');
	$t->click_ok('create_plant_entries_subplots_button', 'id', 'Click Add plant entries button for subplots');
	$t->send_keys_ok('add_plants_per_subplot_num', 'id', '9', 'Set number of plants per subplot to 9');
	$t->click_ok('add_rows_and_columns_to_subplot_plants', 'id', 'Click Assign row and column data checkbox');
	$t->send_keys_ok('rows_per_subplot', 'id', '3', 'Set number of rows per subplot to 3');
	$t->send_keys_ok('cols_per_subplot', 'id', '3', 'Set number of columns per subplot to 3');
	$t->click_ok('add_plants_subplot_save_button', 'id', 'Click Save button to create plants for subplots');
	$t->accept_alert_ok('Accept alert after creating plants for subplots');

	# Full reload here, give the page some time to fire off its requests
	sleep(3);
	$t->wait_for_network_idle();

	# Open fieldmap to verify plot details modal with subplots
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG');

	# Click plot cell to open details modal
	click_plot_cell_ok(0, 2);   # plot FM_SI_103
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open');
	$t->find_element_ok('//h5[contains(text(),"Plot Contents & Structure Hierarchy:")]', 'xpath', 'Verify Plot Contents & Structure Hierarchy heading');

	# Verify subplot structure and 3x3 plant coordinate grid
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]', 'xpath', 'Find subplot plant grid table');
	$t->find_element_ok('//div[contains(@class,"show")]//table[contains(@class,"plant-grid-table")]//th[text()="3"]', 'xpath', 'Find plant grid row/column header 3');
	my $plant_cells = $t->driver->find_elements('//div[contains(@class,"show")]//td[contains(@class,"plant-grid-cell")]', 'xpath');
	is(scalar(@$plant_cells), 9, 'Subplot grid contains 9 plant cells');
	$t->find_element_ok('//div[contains(@class,"show")]//pre[contains(text(),"subplot")]', 'xpath', 'Verify subplot hierarchy in JSON pre block');

	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');

	# =========================================================================
	# Plot Camera Icon & Images
	# =========================================================================
	# Verify legend displays "Plot Has Image" item
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(normalize-space(),"Plot Has Image")]', 'xpath', 'Find "Plot Has Image" item in legend');
	$t->find_element_ok('//div[@id="legend_list"]//span[contains(normalize-space(),"Plot Has Image")]//img[contains(@src,"plot_images.png")]', 'xpath', 'Find camera icon image in legend');

	# Verify no camera icon exists on plot cells before image upload
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect" and @fill="#ff8c00"]', 'xpath')}), 'No camera icons on plots initially');

	# Prepare test image using Fieldbook App naming pattern: <observationUnitName>_<traitname>_<number>_<timestamp>.jpg
	my $image_filename = 'FM_SI_103_rootquality_1_2024-01-01-12-00-00.jpg';
	my $source_image   = $f->config->{basepath} . '/t/data/cassava_image.jpg';
	my $temp_image     = "/tmp/$image_filename";
	copy($source_image, $temp_image) or die "Could not copy $source_image to $temp_image: $!";

	# Open the image upload dialog via trial images section button
	$t->click_ok('trial_images_section_onswitch', 'id', 'Open trial images section');
	$t->wait_for_working_dialog();
	$t->click_ok('upload_images_link', 'id', 'Click Add New Image button to open upload modal');

	# Upload and verify image file
	my $upload_path;
	try {
		$upload_path = $t->driver->upload_file($temp_image);
	} catch {
		die "Failed to upload $temp_image: $_";
	};

	$t->send_keys_ok('upload_images_file_input', 'id', $upload_path, 'Input image filename');
	$t->driver->execute_script(q{
		document.getElementById('upload_images_file_input').dispatchEvent(new Event('input', { bubbles: true }));
	});

	$t->click_ok('upload_images_submit_verify', 'id', 'Click Verify button in upload modal');
	$t->wait_for_working_dialog();

	$t->find_element_ok('//div[@id="upload_images_status"]//li[contains(@class,"list-group-item-success")]', 'xpath', 'Image verification success message displayed');
	$t->find_element_ok('//button[@id="upload_images_submit_store" and not(@disabled)]', 'xpath', 'Store button is enabled after verification');

	# Store the verified image
	$t->click_ok('upload_images_submit_store', 'id', 'Click Store button in upload modal');
	ok((wait_until {
		scalar(@{$t->driver->find_elements('//div[@id="upload_images_status"]//li[contains(@class,"list-group-item-success") and contains(.,"uploaded image")]', 'xpath')}) > 0;
	} timeout => 30, interval => 1), 'Wait for image upload and store to complete');

	$t->click_ok('//div[@id="upload_images_dialog"]//button[contains(text(),"Close")]', 'xpath', 'Close upload images modal');
	unlink $temp_image if -e $temp_image;

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/${trial_id}", "Reload trial $trial_id page to view updated fieldmap with image");
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on reloaded page');

	# Verify orange camera icon badge rendered on plot tile FM_SI_103
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect" and @fill="#ff8c00"]', 'xpath', 'Find orange camera icon on plot tile');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(5, 5) scale(0.6)"]/*[local-name()="circle" and @fill="#ffffff"]', 'xpath', 'Find white lens circle of camera icon');

	# Click the plot tile with the camera icon and verify image display in Plot Details modal
	$t->click_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g"][.//*[local-name()="rect" and @fill="#ff8c00"]]/*[local-name()="rect" and @width="50"]', 'xpath', 'Click plot square that has camera icon');
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(.,"FM_SI_103")]', 'xpath', 'Verify plot details modal opened for FM_SI_103');

	ok((wait_until {
		scalar(@{$t->driver->find_elements('//div[contains(@class,"show")]//h5[strong[contains(text(),"Plot Images:")]]', 'xpath')}) > 0;
	} timeout => 15, interval => 1), 'Wait for Plot Images section to appear in details modal');
	$t->find_element_ok('//div[contains(@class,"show")]//h5[strong[contains(text(),"Plot Images:")]]', 'xpath', 'Verify Plot Images heading displayed');
	$t->find_element_ok('//div[contains(@class,"show")]//h5[strong[contains(text(),"Plot Images:")]]/following-sibling::div//img', 'xpath', 'Verify plot image thumbnail rendered in details modal');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal');

	# Verify uploaded image is also listed in Trial Images section table
	$t->click_ok('trial_images_section_onswitch', 'id', 'Open trial images section to verify image table');
	$t->wait_for_working_dialog();
	ok((wait_until {
		scalar(@{$t->driver->find_elements('//table[@id="plot_images_results"]//td[contains(.,"FM_SI_103")]', 'xpath')}) > 0;
	} timeout => 15, interval => 1), 'Verify uploaded image listed in Trial Images table');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
