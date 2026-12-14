use lib 't/lib';

use Test::More;
use SGN::Test::WWW::WebDriver;
use SGN::Test::Fixture;
use Selenium::Remote::WDKeys 'KEYS';
use Selenium::Remote::WebElement;
use Selenium::Waiter qw(wait_until);
use Data::Dumper;

use strict;

my $f = SGN::Test::Fixture->new();

my $t = SGN::Test::WWW::WebDriver->new();

my $schema = $f->bcs_schema();
my $treatment_cv = $schema->resultset("Cv::Cv")->find({ name => 'experiment_treatment' });
ok($treatment_cv, 'found the experiment_treatment CV in the fixture database');

my $treatment_name = 'test treatment';

# Count the treatments of this name currently in the database. Compared before
# and after rather than assumed to be zero, so that a rerun against an already
# dirty database still works.
sub treatment_count {
    my $name = shift;

    return 0 unless $treatment_cv;

    return $schema->resultset("Cv::Cvterm")->search({
        name  => $name,
        cv_id => $treatment_cv->cv_id()
    })->count();
}

my $pre_treatment_count = treatment_count($treatment_name);

$t->while_logged_in_as("curator", sub {
    $t->get_ok('/treatments/design');

    $t->find_element_ok('new_treatment_name', 'id', 'fill treatment name field')->send_keys($treatment_name);

    $t->find_element_ok('new_treatment_definition', 'id', 'fill treatment definition field')->send_keys("A fake test treatment to see if the treatment designer can make new treatments during selenium tests.");

    my $format_select = $t->find_element_ok('new_treatment_format_select', 'id', 'select categorical trait format')->click();

    $t->driver->find_element('//select[@id="new_treatment_format_select"]/option[@value="categorical"]', 'xpath')->click();

    $t->find_element_ok('new_treatment_add_category', 'id', 'name first category')->send_keys("control");
    $t->find_element_ok('new_treatment_category_ordinal', 'id', 'assign first category as 0')->send_keys("0");
    $t->find_element_ok('new_treatment_add_category_btn', 'id', 'create first category')->click();

    $t->find_element_ok('new_treatment_add_category', 'id', 'name second category')->send_keys("high");
    $t->find_element_ok('new_treatment_category_ordinal', 'id', 'assign second category as 1')->send_keys("1");
    $t->find_element_ok('new_treatment_add_category_btn', 'id', 'create second category')->click();

    $t->find_element_ok('new_treatment_add_category', 'id', 'name bad category')->send_keys("testtesttest");
    $t->find_element_ok('new_treatment_category_ordinal', 'id', 'assign bad category as 33')->send_keys("33");
    $t->find_element_ok('new_treatment_add_category_btn', 'id', 'create bad category')->click();

    $t->find_element_ok('new_treatment_remove_category_btn', 'id', 'delete bad category')->click();

    # A parent term typed into the "Chain to existing term(s)" field is only
    # submitted once the + button moves it into the list below. Anything left in
    # the field has to block the submit, otherwise it is silently dropped and
    # the new treatment is chained to the treatment root instead.
    $t->set_value_ok(
        'new_treatment_parent_term',
        'id',
        'enter a parent term without clicking +',
        'Legacy experiment treatment|EXPERIMENT_TREATMENT:0000000');

    $t->click_ok('new_treatment_submit_btn', 'id', 'submit with an uncommitted parent term');

    my $pending_alert = $t->get_alert_text();
    ok($pending_alert =~ m/Did you finish entering parent terms/i, 'uncommitted parent term is reported instead of silently dropped');
    $t->accept_alert_ok('accept uncommitted parent term alert');

    is(treatment_count($treatment_name), $pre_treatment_count, 'blocked submit did not create a treatment');

    # Same again, but with a parent term already committed to the list. This is
    # the case that a "is the parent list empty" check would let through.
    $t->click_ok('new_treatment_add_parent_btn', 'id', 'add the first parent term to the list');

    $t->set_value_ok(
        'new_treatment_parent_term',
        'id',
        'enter a second parent term without clicking +',
        'Other experiment treatment|EXPERIMENT_TREATMENT:0000001');

    $t->click_ok('new_treatment_submit_btn', 'id', 'submit with a second uncommitted parent term');

    $pending_alert = $t->get_alert_text();
    ok($pending_alert =~ m/Did you finish entering parent terms/i, 'uncommitted parent term is reported when the parent list is not empty');
    $t->accept_alert_ok('accept second uncommitted parent term alert');

    is(treatment_count($treatment_name), $pre_treatment_count, 'blocked submit with a committed parent term did not create a treatment');

    # Remove the committed parent term and submit for real.
    $t->click_ok('new_treatment_remove_parent_btn', 'id', 'remove the committed parent term');
    $t->find_element_ok('new_treatment_parent_term', 'id', 'find parent term field')->clear();

    $t->find_element_ok('new_treatment_submit_btn', 'id', 'submit new treatment')->click();

    my $saved_alert = $t->get_alert_text();
    ok($saved_alert =~ m/New treatment saved/i, 'treatment was saved once the parent term field was empty');
    $t->accept_alert_ok('accept new treatment saved alert');

    is(treatment_count($treatment_name), $pre_treatment_count + 1, 'exactly one new treatment was created');
});

done_testing();