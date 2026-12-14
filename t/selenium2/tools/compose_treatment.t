
use strict;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use SGN::Test::WWW::WebDriver;

my $t = SGN::Test::WWW::WebDriver -> new();
my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;

$t->while_logged_in_as("curator", sub {

    # =========================================================================
    # Create new treatment
    # =========================================================================

    $t->get_ok('/treatments/design', 'open treatment design');
    $t->find_element_ok('new_treatment_name', 'id', 'wait for page to load');
    $t->send_keys_ok('new_treatment_name', 'id', 'Water', 'enter treatment name');
    $t->send_keys_ok('new_treatment_definition', 'id', 'Apply water to a plot 0=no 1=yes', 'enter treatment definition');
    $t->click_ok('//select[@id="new_treatment_format_select"]/option[@value="boolean"]', 'xpath', 'select "boolean" as value for treatment format');
    $t->click_ok('new_treatment_submit_btn', 'id', 'submit new treatment');
    $t->accept_alert_ok('accept new treatment saved');

    # =========================================================================
    # Selecting and clearing components
    # =========================================================================

    $t->get_ok('/tools/compose_treatment/', 'Open compose treatment page');

    $t->click_ok('//select[@id="attribute_select"]/option[contains(@title, "alanine")]', 'xpath', 'Click attribute alanine');
    $t->click_ok('//select[@id="experiment_treatment_select"]/option[contains(@title, "Water")]', 'xpath', 'Click treatment water');
    $t->click_ok('//select[@id="toy_select"]/option[contains(@title, "month 6")]', 'xpath', 'Click time month 6');

    # Check expected values for the new trait
    my $new_treatments = $t->get_attribute_ok("new_traits", "id", "innerHTML", "Get new treatments");
    like($new_treatments, qr/Water|alanine|month 6/, "New composed treatment is Water|alanine|month 6");

    # Clear attribute component
    $t->click_ok('attribute_select_clear', 'id', 'Clear attribute component');
    my $el = $t->find_element('//select[@id="attribute_select"]/option[contains(@title, "alanine")]', 'xpath');
    is($el->is_selected(), '0', 'Attribute is no longer selected');
    $new_treatments = $t->get_attribute_ok("new_traits", "id", "innerHTML", "Get new treatments");
    like($new_treatments, qr/Water|month 6/, "New composed treatment is Water|month 6");

    # Clear time component
    $t->click_ok('toy_select_clear', 'id', 'Clear time component');
    $el = $t->find_element('//select[@id="toy_select"]/option[contains(@title, "month 6")]', 'xpath');
    is($el->is_selected(), '0', 'Time is no longer selected');

    # TBD: Unclear why 'Water' still remains as a possible new treatment candidate, even though
    # it already exists. The logic is in SGN::Model::Cvterm->get_trait_from_exact_components
    # troubleshooting should be directed at the intersect_sql DB query.

    # $new_treatments = $t->get_attribute_ok("new_traits", "id", "innerHTML", "Get new treatments");
    # like($new_treatments, qr/No new treatments/, 'No new treatments after time component is removed');
    # my $existing_traits = $t->get_attribute_ok("existing_traits", "id", "innerHTML", "Get new traits");
    # like($existing_traits, qr/Water/, 'Existing trait is Water');

    # Clear treatment component
    $t->click_ok('experiment_treatment_select_clear', 'id', 'Clear treatment component');
    my $el = $t->find_element('//select[@id="experiment_treatment_select"]/option[contains(@title, "Water")]', 'xpath');
    is($el->is_selected(), '0', 'Treatment is no longer selected');

    # =========================================================================
    # Creating a composed treatment
    # =========================================================================

    $t->click_ok('//select[@id="attribute_select"]/option[contains(@title, "alanine")]', 'xpath', 'Click attribute alanine');
    $t->click_ok('//select[@id="experiment_treatment_select"]/option[contains(@title, "Water")]', 'xpath', 'Click trait Water');
    $t->click_ok('//select[@id="toy_select"]/option[contains(@title, "month 6")]', 'xpath', 'Click time month 6');

    # Select final treatment
    $t->click_ok('//select[@id="new_traits"]/option[@title="Water|alanine|month 6"]', 'xpath', "Click composed trait Water|alanine|month 6");

    # Submit composed treatment
    $t->click_ok('compose_trait', 'id', 'Click submit button');
    $t->find_element_ok('traits_saved_message', 'id', 'Find traits saved message');
    $t->click_ok('traits_saved_close_button', 'id', 'Closed saved dialog box');

    # =========================================================================
    # Viewing composed trait components
    # =========================================================================

    # Open trait cvterm page
    my $trait_id = $schema->resultset("Cv::Cvterm")->find({name => 'Water|alanine|month 6'})->cvterm_id();
    $t->get_ok("/cvterm/$trait_id/view");

    # Open treatment tree
    my $composed_traits_id = $schema->resultset("Cv::Cvterm")->find({name => 'Composed experimental treatment ontology'})->cvterm_id();
    $t->click_ok("open_cvterm_$composed_traits_id", 'id', 'Open COMP tree');
    $t->click_ok("open_cvterm_$trait_id", "id", 'Open trait tree');

    # Locate all expected components
    $t->find_element_ok('CHEBI:16449', 'link_text', 'Locate attribute component');
    $t->find_element_ok('EXPERIMENT_TREATMENT:0000002', 'link_text', 'Locate treatment component');
    $t->find_element_ok('TIME:0000065', 'link_text', 'Locate year component');

});

$t->driver->quit();
$f->clean_up_db();
done_testing();
