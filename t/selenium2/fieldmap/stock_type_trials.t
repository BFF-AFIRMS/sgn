=head1 DESCRIPTION

Field map coverage for trials whose stock type is not accessions: crosses and
family names. Each trial is created by the test itself, so this file asserts
nothing about the shared fixture data and leaves nothing behind that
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
	# Alternative Stock Type: Cross
	# =========================================================================
	my $cross_trial_id = create_trial_with_stock_type(
		'Test_Cross_Fieldmap_Trial',
		'cross',
		['TEST_CROSS_01', 'TEST_CROSS_02', 'TEST_CROSS_03', 'TEST_CROSS_04']
	);

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$cross_trial_id", 'Navigate to created cross trial page');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on cross trial');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on cross trial');

	# Verify "Cross" in Color By dropdown
	$t->find_element_ok('//label[contains(text(),"Color By:")]/following-sibling::select/option[@value="germplasm" and text()="Cross"]', 'xpath', 'Find "Cross" option in Color By select');

	# Verify "Cross Name" in Label By dropdown
	$t->find_element_ok('//label[contains(text(),"Label By:")]/following-sibling::select/option[@value="germplasm" and normalize-space()="Cross Name"]', 'xpath', 'Find "Cross Name" option in Label By select');

	# Label by Cross Name and verify labels in SVG
	set_label_by('germplasm');
	find_plot_label_ok('TEST_CROSS_01', 0, 1, staggered => 1);
	find_plot_label_ok('TEST_CROSS_02', 1, 1, staggered => 1);
	find_plot_label_ok('TEST_CROSS_03', 0, 0, staggered => 1);
	find_plot_label_ok('TEST_CROSS_04', 1, 0, staggered => 1);

	# Click plot cell to open details modal
	click_plot_cell_ok(0, 1);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open for cross plot');
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(normalize-space(),"Cross Name:")]]/td[2][contains(normalize-space(),"TEST_CROSS_01")]', 'xpath', 'Verify Cross Name displayed in summary table');
	$t->find_element_ok('//div[contains(@class,"show")]//a[contains(normalize-space(),"Replace Cross")]', 'xpath', 'Verify "Replace Cross" tab title');

	# Switch to Replace Cross tab and verify labels
	$t->click_ok('//div[contains(@class,"show")]//a[contains(normalize-space(),"Replace Cross")]', 'xpath', 'Click Replace Cross tab');
	$t->find_element_ok('//div[contains(@class,"show")]//label[contains(normalize-space(),"New Cross Name:")]', 'xpath', 'Verify "New Cross Name:" label');
	$t->find_element_ok('//div[contains(@class,"show")]//button[contains(normalize-space(),"Update Cross")]', 'xpath', 'Verify "Update Cross" button');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal for cross plot');

	# Interactive Hover Tooltip for Cross Plot
	hover_plot_cell(0, 1);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip") and contains(.,"TEST_CROSS_01")]', 'xpath', 'Tooltip displays cross name on hover');
	unhover_plot_cell(0, 1);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover from cross plot');

	# =========================================================================
	# Alternative Stock Type: Family
	# =========================================================================
	my $family_trial_id = create_trial_with_stock_type(
		'Test_Family_Fieldmap_Trial',
		'family_name',
		['TEST_FAMILY_01', 'TEST_FAMILY_02', 'TEST_FAMILY_03', 'TEST_FAMILY_04']
	);

	$t->wait_for_network_idle();
	$t->get_ok("/breeders/trial/$family_trial_id", 'Navigate to created family trial page');
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section on family trial');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG on family trial');

	# Verify "Family" in Color By dropdown
	$t->find_element_ok('//label[contains(text(),"Color By:")]/following-sibling::select/option[@value="germplasm" and text()="Family"]', 'xpath', 'Find "Family" option in Color By select');

	# Verify "Family Name" in Label By dropdown
	$t->find_element_ok('//label[contains(text(),"Label By:")]/following-sibling::select/option[@value="germplasm" and normalize-space()="Family Name"]', 'xpath', 'Find "Family Name" option in Label By select');

	# Label by Family Name and verify labels in SVG
	set_label_by('germplasm');
	find_plot_label_ok('TEST_FAMILY_01', 0, 1, staggered => 1);
	find_plot_label_ok('TEST_FAMILY_02', 1, 1, staggered => 1);
	find_plot_label_ok('TEST_FAMILY_03', 0, 0, staggered => 1);
	find_plot_label_ok('TEST_FAMILY_04', 1, 0, staggered => 1);

	# Click plot cell to open details modal
	click_plot_cell_ok(0, 1);
	$t->find_element_ok('//div[contains(@class,"show")]//h4[contains(@class,"modal-title") and contains(text(),"Plot Details")]', 'xpath', 'Plot details modal is open for family plot');
	$t->find_element_ok('//div[contains(@class,"show")]//tr[td[contains(normalize-space(),"Family Name:")]]/td[2][contains(normalize-space(),"TEST_FAMILY_01")]', 'xpath', 'Verify Family Name displayed in summary table');
	$t->find_element_ok('//div[contains(@class,"show")]//a[contains(normalize-space(),"Replace Family")]', 'xpath', 'Verify "Replace Family" tab title');

	# Switch to Replace Family tab and verify labels
	$t->click_ok('//div[contains(@class,"show")]//a[contains(normalize-space(),"Replace Family")]', 'xpath', 'Click Replace Family tab');
	$t->find_element_ok('//div[contains(@class,"show")]//label[contains(normalize-space(),"New Family Name:")]', 'xpath', 'Verify "New Family Name:" label');
	$t->find_element_ok('//div[contains(@class,"show")]//button[contains(normalize-space(),"Update Family")]', 'xpath', 'Verify "Update Family" button');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Close")]', 'xpath', 'Close plot details modal for family plot');

	# Interactive Hover Tooltip for Family Plot
	hover_plot_cell(0, 1);
	$t->find_element_ok('//div[contains(@class,"fieldmap-tooltip") and contains(.,"TEST_FAMILY_01")]', 'xpath', 'Tooltip displays family name on hover');
	unhover_plot_cell(0, 1);
	ok(!scalar(@{$t->driver->find_elements('//div[contains(@class,"fieldmap-tooltip")]', 'xpath')}), 'Tooltip dismissed after unhover from family plot');
});

$t->driver->quit();
$f->clean_up_db();
done_testing();
