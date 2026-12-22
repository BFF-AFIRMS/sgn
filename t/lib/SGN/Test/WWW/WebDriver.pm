
=head1 NAME

SGN::Test::WWW::WebDriver - a wrapper around the Selenium::Remote::Driver tailored to the SGN codebase

=head1 SYNOPSYS

Your test script should look somewhat like this:

use strict;
use SGN::Test::WWW::WebDriver;

my $swd = SGN::Test::WWW::WebDriver->new();

$swd->get_ok('/my_favorite_url');
$swd->find_element_ok('frufrubutton', 'id');
# etc...

=head1 DESCRIPTION

This class does not inherit from Selenium::Remote::Driver, because that class is not implemented in Moose. Instead, this class has_a Selenium::Remote::Driver, which is accessible with the driver() accessor.

There are a number of convenience methods:

Perform logins using different account statuses:

* login_as($user_type) # curator, submitter, user

* logout() 

* while_logged_in_as($user_type, sub { ... })


Note that these function require the use of the cxgn_fixture database. The database fixture is loaded from a dump each time the tests are run when using the t/test_fixture.pl script.

Convenience accessors for driver functions:

* get() - same as the driver get, except that the host part of the url is added from the conf

* get_ok() - the get() wrapped around and ok

* find_element() - forwards to the driver find_element() function

* find_element_ok() - wraps the find_element in an ok() test.

For all other driver functions, use the driver() accessor, for example: $swd->driver->get_window_size().

=head1 AUTHOR

Lukas Mueller <lam87@cornell.edu>

=cut

 

package SGN::Test::WWW::WebDriver;

use Moose;

use Try::Tiny;
use Test::More;
use File::Spec::Functions;
use File::Compare qw(compare);
use Text::Diff qw(diff);
use Selenium::Remote::Driver;
use Selenium::Waiter qw(wait_until);
use Selenium::Remote::WDKeys 'KEYS';
use Selenium::Remote::Commands;
use Selenium::Remote::Spec;
use Time::HiRes qw(time);

my $JS_LOGGING = 0;

has 'host' => ( is => 'rw',
	      isa => 'Str',
		default => sub { $ENV{SGN_TEST_SERVER} },
    );

# The majority of the time, explicit waits are used. Setting an explicit wait
# shorter than the implicit wait has no effect. Thus, the implicit wait serves
# as the lower bound when a custom timeout parameter is provided. 
has 'implicit_wait' => ( is => 'rw', default => 10 * 1000 );
has 'explicit_wait' => ( is => 'rw', default => 90 * 1000 );

has 'driver' => ( is => 'rw',
          isa => 'Selenium::Remote::Driver',
          lazy => 1,
          builder => '_build_driver',
          trigger => sub {
              my ($self, $driver) = @_;
              $self->_configure_driver_timeouts($driver);
          },
    );

sub _build_driver {
    my $self = shift;
    my $driver = Selenium::Remote::Driver->new(
        'base_url' => $self->host(),
        'remote_server_addr' => $ENV{SGN_REMOTE_SERVER_ADDR} || 'localhost'
    );
    $self->_configure_driver_timeouts($driver);
    return $driver;
}

sub _configure_driver_timeouts {
    my ($self, $driver) = @_;
    $driver->set_timeout('implicit', $self->implicit_wait);
    $driver->set_timeout('page load', $self->implicit_wait);
}

has 'js_logs' => (
    is      => 'rw',
    isa     => 'ArrayRef',
    default => sub { [] },
);

Selenium::Remote::Spec::get_spec();
$Selenium::Remote::Spec::spec_parsed->{'uploadFile'} = {
    method             => 'POST',
    url                => '/session/:sessionId/se/file',
    no_content_success => 0,
    description        => 'Upload File',
};

sub collect_js_logs {
    my $self = shift;
    return unless $self->{driver} && $JS_LOGGING;

    my $header = _sanitize_action(shift);

    try {
        my $logs = $self->driver->execute_script('return window.jsErrorsAndLogs || [];');
        if (ref($logs) eq 'ARRAY' && @$logs) {
            push @{$self->js_logs}, "--- $header ---" if $header;
            push @{$self->js_logs}, @$logs;
            $self->driver->execute_script('window.jsErrorsAndLogs = [];');
        }
    } catch {
        # Ignore if alert is present or page is currently unloading
    };
}

sub DEMOLISH {
    my $self = shift;
    $self->collect_js_logs();
    my $logs = $self->js_logs;
    if (ref($logs) eq 'ARRAY' && @$logs) {
        print STDERR "\n--- CLIENT-SIDE JS ERRORS AND LOGS ---\n";
        foreach my $log (@$logs) {
            print STDERR "  $log\n";
        }
        print STDERR "--------------------------------------\n\n";
    }
}

has 'user_data' => ( is => 'rw',
		     isa => 'Ref',
		     default => sub { 
			 {
			     curator   => { username => 'janedoe',
					    password => 'secretpw',
			     },
			     user      => { username => 'freddy',
					    password => 'atgc',
			     },
			     submitter => { username => 'johndoe',
					    password => 'secretpw',
			     },
			 }
		     });

sub login_as { 
    my $self = shift;
    my $role = shift;
    $self->login( $self->user_data()->{$role}->{username},
		  $self->user_data()->{$role}->{password},
	);
}

sub login { 
    my $self = shift;
    my $username = shift;
    my $password = shift;
    
    $self->get("/user/login");
    sleep(2);

    $self->send_keys("username", "id", $username);
    $self->send_keys("password", "name", $password);
    $self->click("submit_password", "id");

    sleep(2); # Determined empirically, prevents an "error has occurred" alert
}

sub logout { 
    my $self = shift;
    return $self->get("/user/logout");
}

sub logout_ok { 
    my $self = shift;
    my $test_name = shift || "logout test";
    ok($self->logout(), $test_name);
}

sub while_logged_in_as {
    my ($self, $user_type, $sub) = @_;

    $self->login_as($user_type);
    try {
            $sub->( );
    } catch {
	die $_;
    } finally {
	$self->logout;
    };
}


sub base_url { 
    my $self = shift;
    return $self->host();
}

sub click {
    my ($self, $name, $method, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    my $action = "click_$name";
    $self->collect_js_logs($action);

    return wait_until {
        $self->screenshot($action);

        my $element = $options->{scrollto}
            ? $self->scroll_into_view($name, $method, timeout => $options->{timeout})
            : $self->driver->find_element($name, $method);
        $element->click();
    } timeout => $options->{timeout};
}

sub click_ok {
    my ($self, $name, $method, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for click_ok\n";
    ok(
        my $element = $self->click(
            $name,
            $method,
            timeout  => $options->{timeout},
            scrollto => $options->{scrollto},
        ),
        $test_name
    );
    return $element;
}

sub click_option {
    my ($self, $name, $method, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    my $action = "click_option_$name";
    $self->collect_js_logs($action);

    return wait_until {
        $self->screenshot($action);

        my $element = $self->driver->find_element($name, $method);
        $self->driver->execute_script(q{
            const el = arguments[0];
            if (!el) return;
            const select = el.closest('select');
            if (select) {
                select.scrollIntoView({ block: 'center' });
                el.selected = true;
                const valSetter = Object.getOwnPropertyDescriptor(window.HTMLSelectElement.prototype, 'value');
                if (valSetter && valSetter.set) {
                    valSetter.set.call(select, el.value);
                } else {
                    select.value = el.value;
                }
                select.dispatchEvent(new Event('input', { bubbles: true }));
                select.dispatchEvent(new Event('change', { bubbles: true }));
            } else {
                el.click();
            }
        }, $element);
        return $element;
    } timeout => $options->{timeout};
}

sub click_option_ok {
    my ($self, $name, $method, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for click_option_ok\n";
    ok(
        my $element = $self->click_option(
            $name,
            $method,
            timeout => $options->{timeout},
        ),
        $test_name
    );
    return $element;
}

sub clear {
    my ($self, $name, $method, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    return wait_until {
        $self->screenshot("clear_$name");
        $self->driver->find_element($name, $method)->clear();
    } timeout => $options->{timeout};
}

sub clear_ok {
    my ($self, $name, $method, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for clear_ok\n";
    ok(my $element = $self->clear($name, $method, timeout => $options->{timeout}), $test_name);
    return $element;
}

sub get { 
    my ($self, $url, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    $self->collect_js_logs("get_$url");

    my $ok = wait_until {
        try {
            $self->driver->get($url);
        } catch {
            if ($_ =~ /unexpected alert open/) {
                print STDERR "get: $_\n";
                return 1;
            }
            die $_;
        }
    } timeout => $options->{timeout};

    # Accept data usage policy if present
    # Use the find_elements method to avoid raising an error if the element doesn't exist
    my @elements = $self->driver->find_elements("usage_policy_agree_submit", "id");
    if (@elements){
        $self->find_element("usage_policy_agree_submit", "id", "click accept usage policy")->click();
    }

    $self->wait_for_network_idle();
    return $ok;
}

sub get_ok { 
    my ($self, $url, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name ||= "get $url test";
    ok($self->get($url, timeout => $options->{timeout}), $test_name);
}
    
sub find_element { 
    my ($self, $name, $method, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    return wait_until {
        $self->screenshot("find_element_$name");
        $self->driver->find_element($name, $method);
    } timeout => $options->{timeout};
}

sub find_element_ok { 
    my ($self, $name, $method, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for find_element_ok\n";
    ok(my $element = $self->find_element($name, $method, timeout => $options->{timeout}), $test_name);
    return $element;
}

sub get_attribute {
    my ($self, $name, $method, $attribute, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    return wait_until {
        $self->screenshot("get_attribute_$attribute");
        $self->driver->find_element($name, $method)->get_attribute($attribute);
    } timeout => $options->{timeout};
}

sub get_attribute_ok {
    my ($self, $name, $method, $attribute, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for get_attribute_ok\n";
    ok( my $element = $self->get_attribute($name, $method, $attribute, timeout => $options->{timeout}), $test_name);
    return $element;
}

sub get_text {
    my ($self, $name, $method, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    return wait_until {
        $self->driver->find_element($name, $method)->get_text();
    } timeout => $options->{timeout};
}

sub get_text_ok {
    my ($self, $name, $method, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for get_text_ok\n";
    ok( my $element = $self->get_text($name, $method, timeout => $options->{timeout}), $test_name);
    return $element;
}

sub send_keys {
    my ($self, $name, $method, $input, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    return wait_until {
        $self->screenshot("send_keys_$name");
        my $el = $self->driver->find_element($name, $method);
        if ($options->{clear}) {
            # Send Ctrl-A: this works better than a separate clear() on number inputs
            $el->send_keys(KEYS->{'control'}, 'a');
        }

        $el->send_keys(_maybe_unwrap($input));
    } timeout => $options->{timeout};
}

sub send_keys_ok {
    my ($self, $name, $method, $input, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    $test_name = $test_name || print STDERR "You can provide a test name parameter for send_keys_ok\n";

    ok( my $element = $self->send_keys($name, $method, $input, timeout => $options->{timeout}, clear => $options->{clear}), $test_name);
    return $element;
}

sub accept_alert {
    my ($self, @args) = @_;
    my $options = $self->_extract_basic_args(@args);

    return wait_until {
        $self->screenshot("accept_alert", 1);
        $self->driver->accept_alert();
    } timeout => $options->{timeout};
}

sub accept_alert_ok { 
    my ($self, @args) = @_;
    my ($test_name, $options) = $self->_extract_ok_args(@args);

    ok($self->accept_alert(timeout => $options->{timeout}), $test_name);
}

sub get_alert_text {
    my ($self, @args) = @_;
    my $options = $self->_extract_basic_args(@args);
    return wait_until {
        return $self->driver->get_alert_text();
    } timeout => $options->{timeout};
}

sub download_linked_file {
    my $self = shift;
    my $link_id = shift;

    my $href = $self->get_attribute($link_id, "id", "href");
    my $cookies = $self->driver()->get_all_cookies();
    
    my $token = "";
    foreach my $cookie (@$cookies) { 
	if ($cookie->{name} eq "sgn_session_id") { 
	    $token = $cookie->{value};
	}
    }

    system("wget --header \"Cookie: sgn_session_id=$token\" --directory-prefix=/tmp $href");


}

=item compare_files_ok($self, $expected_file, $actual_file, $test_name)
Compares the contents of two files and reports the result with a single
ok() test. To make mismatches debuggable, a timestamped and labelled log
containing the expected contents, the actual contents and a unified diff
between them is written to the /screenshots directory. The path to that
log is included in the test name.
=cut
sub compare_files_ok {
    my ($self, $expected_file, $actual_file, $test_name) = @_;

    $test_name ||= "file contents match: $expected_file vs $actual_file";

    my $log_path = $self->log_file_comparison($expected_file, $actual_file, $test_name);

    my $match = compare($expected_file, $actual_file) == 0;

    ok($match, "$test_name (comparison log: $log_path)");

    return $match;
}

=item log_file_comparison($self, $expected_file, $actual_file, $label)
Writes the expected and actual file contents, along with a unified diff,
to a timestamped and labelled log file in the /screenshots directory.
Returns the path to the log file that was written.
=cut
sub log_file_comparison {
    my ($self, $expected_file, $actual_file, $label) = @_;

    my $dir = '/screenshots';
    mkdir $dir unless -d $dir;

    my $timestamp = time() * 100000;
    my $action    = _sanitize_action($label || 'file_comparison');
    my $log_path  = "${dir}/${timestamp}_file_compare_${action}.log";

    my $expected_exists   = -f $expected_file;
    my $actual_exists     = -f $actual_file;
    my $expected_contents = $expected_exists ? _slurp($expected_file) : undef;
    my $actual_contents   = $actual_exists   ? _slurp($actual_file)   : undef;

    my $diff_text = '';
    if (defined $expected_contents && defined $actual_contents) {
        $diff_text = diff(
            \$expected_contents,
            \$actual_contents,
            {
                STYLE      => 'Unified',
                FILENAME_A => $expected_file,
                FILENAME_B => $actual_file,
            }
        );
    }

    open my $fh, '>', $log_path or die "Could not open comparison log '$log_path' $!";
    print $fh "=== File comparison ===\n";
    print $fh "Label:         $label\n";
    print $fh "Expected file: $expected_file" . ($expected_exists ? '' : ' (MISSING)') . "\n";
    print $fh "Actual file:   $actual_file"   . ($actual_exists   ? '' : ' (MISSING)') . "\n";
    print $fh "Date:          " . localtime() . "\n";
    print $fh "\n=== Unified diff (expected -> actual) ===\n";
    print $fh (length $diff_text ? $diff_text : "(no differences)\n");
    print $fh "\n=== Expected contents ($expected_file) ===\n";
    print $fh (defined $expected_contents ? $expected_contents : "(file not found)\n");
    print $fh "\n=== Actual contents ($actual_file) ===\n";
    print $fh (defined $actual_contents ? $actual_contents : "(file not found)\n");
    print $fh "\n";
    close $fh;

    print STDERR "compare_files_ok: comparison details written to $log_path\n";

    return $log_path;
}

=item set_value_ok($self, $name, $method, $test_name, $value)
Uses JavaScript to set the value of an input element more reliably
than sending keys.
=cut
sub set_value_ok {
    my ($self, $name, $method, $test_name, $value) = @_;

    my $element = $self->find_element_ok($name, $method, $test_name);
    $self->driver->execute_script("arguments[0].value = arguments[1];", $element, $value);
    $self->driver->execute_script("arguments[0].dispatchEvent(new Event('change'));", $element);

    return $element;
}


=item wait_for_working_dialog($self, $max, $id)
Waits for a working dialog to disappear.  The default id is "working_modal".

The React pages show their own busy dialog ("working_modal_react") alongside the
Bootstrap "working_modal" that the jQuery pages still use, so with the default
id both are polled and the wait returns only once neither of them is visible.
With an explicit $id (for example "blast_working_modal") only that element is
waited on.
=cut
sub wait_for_working_dialog {
    my $self = shift;
    my $max = shift || 300;
    my $id = shift || "working_modal";

    # The Bootstrap #working_modal is still used by the legacy jQuery pages;
    # the React pages show their own busy <dialog> instead (see
    # js/source/include/working_modal/components/WorkingModal.tsx). Wait until
    # neither of them is on screen.
    my @ids = ($id);
    push @ids, 'working_modal_react' if $id eq 'working_modal';

    $self->screenshot("wait_for_working_dialog_${id}_start");

    sleep(3);

    $self->screenshot("wait_for_working_dialog_${id}_check");

    my $is_hidden = 0;
    my $count = 0;
    print STDERR "... waiting for working dialog (" . join(', ', @ids) . ") ...\n";
    while ( !$is_hidden && $count < $max ) {
        my $is_shown = eval {
            $self->driver->execute_script(q{
                var ids = arguments[0];
                var shown = function (el) {
                    return !!el && !!(el.offsetWidth || el.offsetHeight || el.getClientRects().length);
                };
                return ids.some(function (id) { return shown(document.getElementById(id)); });
            }, \@ids);
        };
        # A navigation or a background alert can make execute_script fail; that
        # is not evidence that the dialog has gone, so keep waiting.
        $is_hidden = defined $is_shown ? !$is_shown : 0;
        $count++;
        sleep(1);
    }

    $self->screenshot("wait_for_working_dialog_${id}_end");
    print STDERR "... working dialog dismissed ...\n";
}

=item wait_for_spinner($self, $name, $method)
Waits for an element to appear and disappear.
=cut
sub wait_for_spinner {
    my $self = shift;
    my ($name, $method) = @_;

    wait_until {
        print STDERR "Waiting for spinner to appear...\n";
        $self->driver->find_element($name, $method)->is_displayed();
    } and wait_until {
        print STDERR "Waiting for spinner to disappear...\n";
        $self->driver->find_element($name, $method)->is_hidden();
    };
}

=item wait_for_alert_appear($self)
Waits for an alert to appear
=cut
sub wait_for_alert_appear {
    my $self = shift;
    my $options = $self->_extract_basic_args(@_);
    wait_until {
        my $alert_text;

        try {
            $self->screenshot("wait_for_alert_appear", 1);
            $alert_text = $self->driver->get_alert_text();
        } catch {
            $alert_text = undef;
        };

        return defined $alert_text;
    } timeout => $options->{timeout};
}

=item wait_for_alert_dismissed($self)
Waits for an alert to disappear.
=cut
sub wait_for_alert_dismissed {
    my $self = shift;
    my $options = $self->_extract_basic_args(@_);
    wait_until {
        my $alert_text;

        try {
            $self->screenshot("wait_for_alert_dismissed", 1);
            $alert_text = $self->driver->get_alert_text();
        } catch {
            $alert_text = undef;
        };

        return !defined $alert_text;
    } timeout => $options->{timeout};
}

sub wait_for_network_idle {
    my ($self, @args) = @_;
    my $timeout = $self->_extract_timeout(@args); # in seconds

    my $last_active_requests = -1;
    my $unchanged_count = 0;
    for (1 .. $timeout) {
        $self->screenshot("wait_for_network_idle");

        # If a background alert popped up, dismiss it so execute_script doesn't crash
        try {
            if($self->driver->accept_alert()) {
                print STDERR "wait_for_network_idle -> Dismissed an alert\n";
            }
        } catch {
            # Ignore if no alert is present
        };

        my $active_requests = eval {
            $self->driver->execute_script(
                "return (window.jQuery != null) ? jQuery.active : 0"
            );
        };

        if (!defined $active_requests) {
            print STDERR "wait_for_network_idle -> Failed to get active requests, retrying...\n";
            sleep(1);
            next;
        }

        print STDERR "wait_for_network_idle -> Active requests: $active_requests\n";

        if ($active_requests == $last_active_requests) {
            $unchanged_count++;
        } else {
            $unchanged_count = 0;
            $last_active_requests = $active_requests;
        }

        # Cancelled requests can cause active requests to remain non-zero so
        # instead we check for 3 seconds of no change
        if ($unchanged_count >= 3) {
            print STDERR "wait_for_network_idle -> Active requests has been unchanged for $unchanged_count seconds, assuming network is now idle\n";
            return 1;
        }

        # Faster path if active requests are zero for 1 second, network is idle
        if ($active_requests == 0 && $unchanged_count == 1) {
            print STDERR "wait_for_network_idle -> Network is now idle after $unchanged_count seconds of no active requests\n";
            return 1;
        }

        sleep(1);
    }
    die "Network traffic did not stop in time";
}

=item screenshot
Takes a screenshot of the current browser window. If an alert is expected, it will not attempt to capture the screenshot. The screenshot and any alert text are saved in the '/screenshots' directory.
=cut
sub screenshot {
    my $self = shift;
    my $action = _sanitize_action(shift);
    my $alert_expected = shift;
    
    my $dir = '/screenshots';
    mkdir $dir unless -d $dir;

    my $timestamp = time() * 100000;
    my $filename = "${timestamp}_${action}";

    my $write_text_file = sub {
        my ($text) = @_;
        open my $fh, '>', "$dir/$filename.txt" or die "Could not open file '$dir/$filename.txt' $!";
        print $fh $text;
        close $fh;
    };

    try {
        # Screenshots cannot be taken if an alert is present
        my $alert_text = $self->driver->get_alert_text();

        $write_text_file->($alert_text);
    } catch {
        if ($alert_expected) {
            $write_text_file->("Alert expected but not present");
            return;
        }

        # Otherwise, capture screenshot
        try {
            $self->driver->capture_screenshot("$dir/$filename.png", { 'full' => 1 });
        } catch {
            # Ignore any errors from taking the screenshot
        }
    }
}

sub scroll_into_view {
    my ($self, @args) = @_;
    my $element = $self->find_element(@args);
    $self->scroll_element_into_view($element);
    return $element;
}

sub scroll_element_into_view {
    my ($self, $element) = @_;
    $self->driver->execute_script("arguments[0].scrollIntoView({ block: 'center' });", $element);
    return $element;
}

sub _maybe_unwrap {
    my $param = shift;
    if (ref($param) eq 'ARRAY') {
        return @$param;
    }
    return $param;
}

sub _slurp {
    my $path = shift;
    open my $fh, '<', $path or die "Could not open '$path' $!";
    local $/;
    my $contents = <$fh>;
    close $fh;
    return $contents;
}

sub _sanitize_action {
    my $action = shift;
    # Replace non-alphanumeric characters with underscores
    $action =~ s/[^a-zA-Z0-9]+/_/g;
    $action =~ s/^_|_$//g;
    return $action;
}

sub _extract_timeout {
    my ($self, @args) = @_;
    my $default_timeout = $self->explicit_wait / 1000;

    # Named form: (timeout => $seconds)
    if (@args >= 2 && @args % 2 == 0 && !ref($args[0])) {
        my %named = @args;
        return defined $named{timeout} ? $named{timeout} : $default_timeout;
    }

    return $default_timeout;
}

sub _extract_basic_args {
    my ($self, @args) = @_;

    my $timeout = $self->_extract_timeout(@args);
    my $scrollto = 1;
    my $clear_before = 0;

    if (@args >= 2 && @args % 2 == 0 && !ref($args[0])) {
        my %named = @args;
        if (exists $named{scrollto}) {
            $scrollto = $named{scrollto} ? 1 : 0;
        }
        if (exists $named{clear}) {
            $clear_before = $named{clear} ? 1 : 0;
        }
    }

    return {
        timeout => $timeout,
        scrollto => $scrollto,
        clear => $clear_before,
    };
}

sub _extract_ok_args {
    my ($self, @args) = @_;

    my $test_name = @args % 2 ? shift @args : undef;
    my $basic_args = $self->_extract_basic_args(@args);

    return ($test_name, $basic_args);
}


1;
   
    
