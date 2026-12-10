=head1 DESCRIPTION

Coverage of the "Display Trials in Same Field" view: linked trials are listed as
badges in the header panel, each trial's plots carry a coloured band at the
bottom of the cell, the hover tooltip names the trial, and the layout controls
that cannot apply across several trials are disabled until the view is turned
off again.

Linked trials are the field trials sharing a location and a year, so this file
runs against the fixture's Kasese solgs trial, whose location and year are
shared by two other trials. It also has to give that location a "Field" type,
which the fixture does not store; without it the endpoint refuses to group
anything.

Nothing here depends on the layout of another trial, and nothing is submitted,
so the trial is left as it was found.

=cut

use lib 't/lib';
use strict;
use warnings;

use Test::More;

use CXGN::Trial;
use SGN::Model::Cvterm;

use Shared::Fieldmap;

my ($t, $f) = init_fieldmap_tests();

# The fixture's Kasese solgs trial. Two further trials share its location and
# year, which is what makes it usable for this view.
my $trial_id = 139;

$t->while_logged_in_as("curator", sub {

	# =========================================================================
	# "Display Trials in Same Field" Multi-Trial Visualization
	# =========================================================================
	# Linked trials are the field trials that share this trial's location and
	# year, and that only works when the location's type is "Field". The
	# fixture stores no type for this location, so set it here. update_or_create
	# keeps this idempotent, so a database an earlier run touched is fine.
	my $location_type_cvterm = SGN::Model::Cvterm->get_cvterm_row(
		$f->bcs_schema, 'location_type', 'geolocation_property');
	my $location = CXGN::Trial->new({ bcs_schema => $f->bcs_schema, trial_id => $trial_id })->get_location;
	if (!$location || !@$location) {
		die "Trial $trial_id has no location, so there is nothing to group trials by";
	}
	$f->bcs_schema->resultset('NaturalDiversity::NdGeolocationprop')->update_or_create({
		nd_geolocation_id => $location->[0],
		type_id           => $location_type_cvterm->cvterm_id(),
		rank              => 0,
		value             => 'Field',
	});

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/${trial_id}", "Navigate to trial $trial_id page");
	$t->click_ok('pheno_heatmap_onswitch', 'id', "Open fieldmap section for trial $trial_id");
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', "Find fieldmap SVG on trial $trial_id");

	# Verify initial state of "Display Trials in Same Field"
	$t->find_element_ok('//label[contains(text(),"Display Trials in Same Field")]/input', 'xpath', 'Find Display Trials in Same Field checkbox');
	ok(!$t->driver->find_element('//label[contains(text(),"Display Trials in Same Field")]/input', 'xpath')->is_selected(), 'Display Trials in Same Field checkbox is initially unchecked');
	ok(!scalar(@{$t->driver->find_elements('//strong[contains(text(),"Trials in Same Field:")]', 'xpath')}), 'Trials in Same Field header is not displayed initially');

	# Enable "Display Trials in Same Field"
	$t->click_ok('//label[contains(text(),"Display Trials in Same Field")]/input', 'xpath', 'Check Display Trials in Same Field checkbox');
	$t->wait_for_working_dialog();

	# Verify linked trial badges in header panel
	$t->find_element_ok('//strong[contains(text(),"Trials in Same Field:")]', 'xpath', 'Find Trials in Same Field header');
	$t->find_element_ok('//span[contains(text(),"Kasese solgs trial")]', 'xpath', 'Find badge for Kasese solgs trial');
	$t->find_element_ok('//span[contains(text(),"test_trial")]', 'xpath', 'Find badge for test_trial');
	$t->find_element_ok('//span[contains(text(),"trial2 NaCRRI")]', 'xpath', 'Find badge for trial2 NaCRRI');

	# Verify multiple trial colored bands in the SVG plots
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect" and @fill="#2f4f4f" and @height="4"]', 'xpath', 'Find plot band for Kasese solgs trial (#2f4f4f)');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect" and @fill="#ff8c00" and @height="4"]', 'xpath', 'Find plot band for test_trial (#ff8c00)');
	$t->find_element_ok('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect" and @fill="#ffff00" and @height="4"]', 'xpath', 'Find plot band for trial2 NaCRRI (#ffff00)');

	# Interactive Hover Tooltip in Multi-Trial View
	my $multi_trial_plot_xpath = '//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g"][.//*[local-name()="rect" and @height="4"]]';
	hover_element($multi_trial_plot_xpath);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Trial Name:")]', 'xpath', 'Tooltip displays Trial Name header in multi-trial view');
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip")]//strong[contains(text(),"Trial Name:")]/following-sibling::span', 'xpath', 'Tooltip displays colored Trial Name badge');
	unhover_element($multi_trial_plot_xpath);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover in multi-trial view');

	# Verify controls disabled while linked trials are displayed
	$t->find_element_ok('//label[contains(text(),"Plot Layout:")]/following-sibling::select[@disabled]', 'xpath', 'Plot Layout select is disabled');
	$t->find_element_ok('//label[contains(text(),"Top")]/input[@disabled]', 'xpath', 'Top border checkbox is disabled');
	$t->find_element_ok('//label[contains(text(),"Bottom")]/input[@disabled]', 'xpath', 'Bottom border checkbox is disabled');
	$t->find_element_ok('//label[contains(text(),"Left")]/input[@disabled]', 'xpath', 'Left border checkbox is disabled');
	$t->find_element_ok('//label[contains(text(),"Right")]/input[@disabled]', 'xpath', 'Right border checkbox is disabled');
	$t->find_element_ok('//button[@title="Transpose Display" and @disabled]', 'xpath', 'Transpose button is disabled');
	$t->find_element_ok('//button[@title="Rotate" and @disabled]', 'xpath', 'Rotate button is disabled');
	$t->find_element_ok('//button[@title="Change Dimensions" and @disabled]', 'xpath', 'Change Dimensions button is disabled');
	$t->find_element_ok('//button[@title="Change Secondary Axis" and @disabled]', 'xpath', 'Change Secondary Axis button is disabled');
	$t->find_element_ok('//button[contains(text(),"Submit Layout Changes") and @disabled]', 'xpath', 'Submit Layout Changes button is disabled');

	# Disable "Display Trials in Same Field" and verify re-enabled controls
	$t->click_ok('//label[contains(text(),"Display Trials in Same Field")]/input', 'xpath', 'Uncheck Display Trials in Same Field checkbox');
	$t->wait_for_working_dialog();

	ok(!scalar(@{$t->driver->find_elements('//strong[contains(text(),"Trials in Same Field:")]', 'xpath')}), 'Trials in Same Field header is hidden after unchecking');
	ok(!scalar(@{$t->driver->find_elements('//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect" and @fill="#ff8c00" and @height="4"]', 'xpath')}), 'Plot bands for other trials are removed');
	$t->find_element_ok('//label[contains(text(),"Plot Layout:")]/following-sibling::select[not(@disabled)]', 'xpath', 'Plot Layout select is re-enabled');
	$t->find_element_ok('//label[contains(text(),"Top")]/input[not(@disabled)]', 'xpath', 'Top border checkbox is re-enabled');
	$t->find_element_ok('//label[contains(text(),"Bottom")]/input[not(@disabled)]', 'xpath', 'Bottom border checkbox is re-enabled');
	$t->find_element_ok('//label[contains(text(),"Left")]/input[not(@disabled)]', 'xpath', 'Left border checkbox is re-enabled');
	$t->find_element_ok('//label[contains(text(),"Right")]/input[not(@disabled)]', 'xpath', 'Right border checkbox is re-enabled');
	$t->find_element_ok('//button[@title="Transpose Display" and not(@disabled)]', 'xpath', 'Transpose button is re-enabled');
	$t->find_element_ok('//button[@title="Rotate" and not(@disabled)]', 'xpath', 'Rotate button is re-enabled');
	$t->find_element_ok('//button[@title="Change Dimensions" and not(@disabled)]', 'xpath', 'Change Dimensions button is re-enabled');
	$t->find_element_ok('//button[@title="Change Secondary Axis" and not(@disabled)]', 'xpath', 'Change Secondary Axis button is re-enabled');
	$t->find_element_ok('//button[contains(text(),"Submit Layout Changes") and not(@disabled)]', 'xpath', 'Submit Layout Changes button is re-enabled');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
