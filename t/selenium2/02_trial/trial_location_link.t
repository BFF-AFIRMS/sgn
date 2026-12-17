use lib 't/lib';

use strict;
use warnings;

use Test::More;

use Selenium::Waiter qw(wait_until);
use SGN::Test::WWW::WebDriver;

# Fixture data: the "test_trial" project (137) is located at "test_location"
# (nd_geolocation 23), while "Cornell Biotech" (nd_geolocation 24) is a
# different location, and must be filtered out by the location search.
my $trial_id            = 137;
my $location_name       = 'test_location';
my $other_location_name = 'Cornell Biotech';

# DataTables 2 renders its search box as div.dt-search > input, inside the
# table wrapper div.
my $search_box = '//div[@id="location_table_wrapper"]//div[contains(@class, "dt-search")]/input';

# Every location is drawn as a "leaflet-marker-icon", including the custom
# ExtraMarkers icons.
sub pin_count {
    my ($t) = @_;
    my $pins = $t->driver->find_elements('#location_map .leaflet-marker-icon', 'css');
    return scalar(@$pins);
}

my $t = SGN::Test::WWW::WebDriver->new();

$t->while_logged_in_as("submitter", sub {

    # Baseline: without a search parameter the table shows every location, and so
    # does the map, which proves both have loaded (and that the filtering below
    # does work).
    $t->get_ok('/breeders/locations', 'navigate to the locations page');
    like(
        $t->get_attribute_ok('location_table', 'id', 'innerHTML', 'find the locations table'),
        qr/\Q$other_location_name\E/,
        "unfiltered table shows '$other_location_name'"
    );
    ok((wait_until {
        pin_count($t) > 1;
    }), 'map shows every location when nothing is filtered');

    # The location in the trial details table links to the locations page,
    # filtered down to that location.
    $t->get_ok("/breeders/trial/$trial_id", 'navigate to a trial that has a location');

    my $location_link = $t->get_attribute_ok(
        '//div[@id="trial_location"]/a',
        'xpath',
        'href',
        'find the location link in the trial details'
    );
    like(
        $location_link,
        qr{/breeders/locations\?location_name=$location_name$},
        'trial location links to the locations page with the location name as a search parameter'
    );

    # Following the link pre-fills the search box and filters the table.
    $t->get_ok($location_link, 'follow the location link');

    like(
        $t->driver->get_current_url(),
        qr{/breeders/locations\?location_name=$location_name$},
        'locations page URL carries the location name'
    );
    is(
        $t->get_attribute($search_box, 'xpath', 'value'),
        $location_name,
        'search box is pre-filled with the location name'
    );

    my $table_rows = $t->get_attribute_ok('location_table', 'id', 'innerHTML', 'find the filtered locations table');
    like($table_rows, qr/\Q$location_name\E/, "filtered table shows '$location_name'");
    unlike($table_rows, qr/\Q$other_location_name\E/, "filtered table hides '$other_location_name'");

    # The map shows only the location the table is showing, on first load too: it
    # used to draw every location, ignoring the search. It is rebuilt on a
    # debounce, so the pins have to be waited for.
    ok((wait_until {
        pin_count($t) == 1;
    }), 'map shows only the pin for the filtered location');

    # Reloading the same URL restores the same filtered view.
    $t->get_ok($t->driver->get_current_url(), 'reload the filtered locations page');
    is(
        $t->get_attribute($search_box, 'xpath', 'value'),
        $location_name,
        'search box is still pre-filled after a reload'
    );

    # Changes made in the search box are mirrored back into the URL, so the
    # resulting filtered view can be linked to or bookmarked.
    $t->clear_ok($search_box, 'xpath', 'clear the locations table search box');
    $t->send_keys_ok($search_box, 'xpath', 'Cornell', 'search for a different location');
    ok((wait_until {
        $t->driver->get_current_url() =~ m/[?&]location_name=Cornell/
    }), 'changes to the search box are mirrored back into the URL');
});

$t->driver->quit();
done_testing();
