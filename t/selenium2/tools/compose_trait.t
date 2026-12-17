
use strict;

use lib 't/lib';

use Test::More;
use SGN::Test::Fixture;
use SGN::Test::WWW::WebDriver;

my $t = SGN::Test::WWW::WebDriver -> new();
my $f = SGN::Test::Fixture->new();
my $schema = $f->bcs_schema;

$t->while_logged_in_as("submitter", sub {

    # =========================================================================
    # Selecting and clearing components
    # =========================================================================

    $t->get_ok('/tools/compose_trait/', 'Open compose trait page');

    $t->click_ok('//select[@id="attribute_select"]/option[contains(@title, "alanine")]', 'xpath', 'Click attribute alanine');
    $t->click_ok('//select[@id="trait_root_select"]/option[contains(@title, "cassava trait ontology")]', 'xpath', 'Click trait root cassava trait ontology');
    $t->click_ok('//select[@id="trait_select"]/option[contains(@title, "apical branching")]', 'xpath', 'Click trait apical branching');
    $t->click_ok('//select[@id="toy_select"]/option[contains(@title, "month 6")]', 'xpath', 'Click time month 6');

    # Check expected values for the new trait
    my $new_traits = $t->get_attribute_ok("new_traits", "id", "innerHTML", "Get new traits");
    like($new_traits, qr/apical branching|alanine|month 6/, "New composed trait is apical branching|alanine|month 6");

    # Clear attribute component
    $t->click_ok('attribute_select_clear', 'id', 'Clear attribute component');
    my $el = $t->find_element('//select[@id="attribute_select"]/option[contains(@title, "alanine")]', 'xpath');
    is($el->is_selected(), '0', 'Attribute is no longer selected');
    $new_traits = $t->get_attribute_ok("new_traits", "id", "innerHTML", "Get new traits");
    like($new_traits, qr/apical branching|month 6/, "New composed trait is apical branching|month 6");

    # Clear time component
    $t->click_ok('toy_select_clear', 'id', 'Clear time component');
    $el = $t->find_element('//select[@id="toy_select"]/option[contains(@title, "month 6")]', 'xpath');
    is($el->is_selected(), '0', 'Time is no longer selected');
    $new_traits = $t->get_attribute_ok("new_traits", "id", "innerHTML", "Get new traits");
    like($new_traits, qr/No new traits/, 'No new traits after time component is removed');
    my $existing_traits = $t->get_attribute_ok("existing_traits", "id", "innerHTML", "Get new traits");
    like($existing_traits, qr/Apical Branching/, 'Existing trait is Apical Branching');

    # Clear trait component, resets back to trait root options
    $t->click_ok('trait_select_clear', 'id', 'Clear trait component');
    my $trait_roots = $t->get_attribute_ok("trait_root_select", "id", "innerHTML", "Get trait roots");
    like($trait_roots, qr/cassava trait ontology/, 'Trait roots include cassava trait ontology');
    like($trait_roots, qr/Experimental treatment ontology/, 'Trait roots include Experimental treatment ontology');

    # =========================================================================
    # Creating a composed trait
    # =========================================================================

    $t->click_ok('//select[@id="attribute_select"]/option[contains(@title, "alanine")]', 'xpath', 'Click attribute alanine');
    $t->click_ok('//select[@id="trait_root_select"]/option[contains(@title, "cassava trait ontology")]', 'xpath', 'Click trait root cassava trait ontology');
    $t->click_ok('//select[@id="trait_select"]/option[contains(@title, "apical branching")]', 'xpath', 'Click trait apical branching');
    $t->click_ok('//select[@id="toy_select"]/option[contains(@title, "month 6")]', 'xpath', 'Click time month 6');

    # Select final trait
    $t->click_ok('//select[@id="new_traits"]/option[@title="apical branching|alanine|month 6"]', 'xpath', "Click composed trait apical branching|alanine|month 6");

    # Submit composed trait
    $t->click_ok('compose_trait', 'id', 'Click submit button');
    $t->find_element_ok('traits_saved_message', 'id', 'Find traits saved message');
    $t->click_ok('traits_saved_close_button', 'id', 'Closed saved dialog box');

    # =========================================================================
    # Viewing composed trait components
    # =========================================================================

    # Open trait cvterm page
    my $trait_id = $schema->resultset("Cv::Cvterm")->find({name => 'apical branching|alanine|month 6'})->cvterm_id();
    $t->get_ok("/cvterm/$trait_id/view");

    # Open trait tree
    my $composed_traits_id = $schema->resultset("Cv::Cvterm")->find({name => 'Composed traits'})->cvterm_id();
    $t->click_ok("open_cvterm_$composed_traits_id", 'id', 'Open COMP tree');
    $t->click_ok("open_cvterm_$trait_id", "id", 'Open trait tree');

    # Locate all expected components
    $t->find_element_ok('CHEBI:16449', 'link_text', 'Locate attribute component');
    $t->find_element_ok('CO_334:0000086', 'link_text', 'Locate trait component');
    $t->find_element_ok('TIME:0000065', 'link_text', 'Locate year component');

});

$t->driver->quit();
$f->clean_up_db();
done_testing();
