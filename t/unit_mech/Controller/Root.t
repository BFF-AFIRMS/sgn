use strict;
use warnings;
use Test::More;
use Test::Warn;
use Test::MockObject;
use Data::Dumper;
use URI;

use lib 't/lib';

BEGIN { $ENV{SGN_SKIP_CGI} = 1 } #< don't need to compile all the CGIs
use SGN::Test::WWW::Mechanize;
use SGN::Test qw/ request /;
use SGN::Test::Fixture;
use SGN::Controller::Root;

my $mech = SGN::Test::WWW::Mechanize->new;


$mech->get_ok( '/bare_mason/site/header/body' );
$mech->content_like( qr/BFF-AFIRMS_logo/i, 'has BFF-AFIRMS logo' );
$mech->content_unlike( qr/Cite SGN using/i, 'no footer seen' );
$mech->content_unlike( qr/<html>/i, 'no html opening' );
$mech->content_unlike( qr|</html>|i, 'no html closing' );

$mech->get_ok( '/bare_mason/site/header/head' );
$mech->content_like( qr/<title>/, 'got a title' );
$mech->content_unlike( qr/INSERT_JS_PACK/, 'js insertion seems to have happened' );
$mech->content_unlike( qr/<html>/i, 'no html opening' );

$mech->get_ok( '/bare_mason/site/header/head.mas', 'request with a .mas extension works' );
$mech->content_like( qr/<title>/, 'got a title' );
$mech->content_unlike( qr/INSERT_JS_PACK/, 'js insertion seems to have happened' );
$mech->content_unlike( qr/<html>/i, 'no html opening' );

# ---------------------------------------------------------------------------
# Unauthenticated access to the BrAPI token endpoints
#
# A client that has no session yet (a python or R script, curl, ...) has to be
# able to POST /brapi/v{1,2}/token in order to get one.  That means
# SGN::Controller::Root::auto() must let those requests through instead of
# redirecting them to the HTML login page.
#
# The HTTP path itself is covered elsewhere: _BrAPIv2_core.t POSTs /brapi/v2/token
# and asserts the response shape.  Repeating it here would not catch a missing
# exemption anyway:
# sgn_fixture.conf sets main_production_site_url to http://localhost:3010, and
# auto() has a blanket "allow all routes when testing" escape hatch for that
# URL: every unauthenticated request is allowed in a fixture run
# regardless of the allowlist.
#
# So run_auto() below drives auto() itself, with a production-like
# main_production_site_url, and asserts on the redirect it does or does not
# issue.
# ---------------------------------------------------------------------------

my $f = SGN::Test::Fixture->new();

# Run SGN::Controller::Root::auto() the way Catalyst would for an
# unauthenticated request, with a config that is not the fixture one (so the
# localhost testing "allow all" does not apply). Everything auto() needs
# is stubbed.
sub run_auto {
    my ( $path, $method ) = @_;

    my $config = {
        disable_login            => 0,
        main_production_site_url => 'https://breedbase.example.org',
        dbname                   => 'test_db',
        production_server        => 0,
    };

    my $request = Test::MockObject->new;
    $request->set_always( method => $method );
    $request->set_always( env => {
        REQUEST_URI => $path,
        HTTP_ORIGIN => undef,
    } );
    $request->set_always( uri    => URI->new("http://breedbase.example.org$path") );
    $request->set_always( cookie => undef );

    my $dbc = Test::MockObject->new;
    $dbc->set_always( dbh => $f->dbh );

    my $redirected_to;
    my $res = Test::MockObject->new;
    $res->set_always( headers => Test::MockObject->new );
    # Test::MockObject calls a stub as a method, so the object is the first
    # argument and the redirect target is the second.
    $res->mock( redirect => sub { my ( $self, $url ) = @_; $redirected_to = $url } );

    my $c = Test::MockObject->new;
    $c->set_always( config  => $config );
    $c->set_always( request => $request );
    $c->set_always( req     => $request );
    $c->set_always( res     => $res );
    $c->set_always( dbc     => $dbc );
    $c->set_always( stash   => {} );
    $c->mock( get_conf => sub {
        my ( $self, $name ) = @_;
        return $config->{$name};
    } );

    my $ret = SGN::Controller::Root->auto( $c );

    return { allowed => $ret ? 1 : 0, redirect => $redirected_to };
}

# Control: an ordinary BrAPI call still requires a session, so this proves the
# harness above can see a redirect at all.
my $control = run_auto( '/brapi/v2/studies', 'POST' );
ok( !$control->{allowed}, 'an unauthenticated non-auth BrAPI request is not allowed through' );
is( URI->new( $control->{redirect} )->path, '/user/login', '...it is redirected to the login page' );

my $v1_token = run_auto( '/brapi/v1/token', 'POST' );
ok( $v1_token->{allowed}, '/brapi/v1/token is allowed through without a session' );
is( $v1_token->{redirect}, undef, '...and is not redirected to the login page' );

my $v2_token = run_auto( '/brapi/v2/token', 'POST' );
ok( $v2_token->{allowed}, '/brapi/v2/token is allowed through without a session' );
is( $v2_token->{redirect}, undef, '...and is not redirected to the login page' );

my $login_page = run_auto( '/user/login', 'GET' );
ok( $login_page->{allowed}, '/user/login is still allowed through without a session' );

done_testing;
