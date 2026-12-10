=head1 NAME

Shared::Fieldmap - Shared helper functions for the fieldmap Selenium tests

=head1 SYNOPSIS

  use Shared::Fieldmap;

  my $t = SGN::Test::WWW::WebDriver->new();
  my $f = SGN::Test::Fixture->new();
  init_fieldmap_tests(t => $t, f => $f);

  find_plot_cell_ok(0, 2, $odd_block_fill);
  find_plot_label_ok('103', 0, 2);

=head1 DESCRIPTION

Helpers for driving the field map widget from Selenium: locating plot cells,
labels and axis ticks in the rendered SVG, interacting with the settings panel
and modals, and creating trials to render.

The browser session (C<SGN::Test::WWW::WebDriver>) and the database fixture
(C<SGN::Test::Fixture>) are shared by every helper, and must be registered with
L</init_fieldmap_tests> before any helper is called.

=cut

package Shared::Fieldmap;

use strict;
use warnings;
use Exporter qw(import);
use Test::More;
use JSON qw(decode_json encode_json);
use Selenium::Waiter qw(wait_until);
use SGN::Model::Cvterm;
use CXGN::Trial::TrialCreate;
use CXGN::Trial::TrialLayout;
use SGN::Test::Fixture;
use SGN::Test::WWW::WebDriver;
use Selenium::Firefox::Profile;
use Selenium::Remote::Driver;

our @EXPORT = qw/
    init_fieldmap_tests
    new_fieldmap_driver
    setup_fieldmap_fixture
    reset_trial_layout_state

    $svg_id
    $download_dir

    $border_fill
    $even_block_fill
    $odd_block_fill
    $check_fill
    $overlap_fill
    $overlap_stroke
    @palette

    find_svg_text_ok
    find_svg_square_ok
    click_svg_square_ok
    cell_pos
    find_plot_cell_ok
    click_plot_cell_ok
    double_click_plot_cell_ok
    find_overlapping_cell_ok
    plot_cell_xpath
    hover_element
    unhover_element
    hover_plot_cell
    unhover_plot_cell
    click_synthetic
    find_plot_label_ok
    find_x_val_ok
    find_y_val_ok
    find_sec_x_label_ok
    find_sec_y_label_ok
    find_sec_x_val_ok
    find_sec_y_val_ok
    set_dimensions
    set_secondary_axis
    clear_secondary_axis
    set_layout_view
    set_color_by
    set_label_by
    set_label_size
    find_north_arrow_ok
    set_north_arrow_angle
    get_svg_transform
    mouse_wheel_zoom
    drag_svg
    setup_window_open_handler
    test_print_field_map_ok
    test_download_heatmap_image_ok
    download_spatial_layout_ok
    expected_layout_csv
    create_test_trial
    cassava_demo_layout
    create_trial_from_plots
    add_trial_phenotypes
    set_trial_spatial_adjustments
    create_trial_with_stock_type
    create_trial_with_overlapping_plots
    create_trial_with_intercrop_plots
    create_trial_with_direct_plants
    create_trial_with_geo_coordinates
    reload_trial_fieldmap
/;

# Browser session and database fixture used by the helpers below
our ($t, $f);

# Path used by the browser profile to save downloaded files
our $download_dir = '/selenium/downloads';

# Id of the SVG element containing the rendered field map
our $svg_id = 'fieldmap_chart_svg';

=head2 new_fieldmap_driver

  my $driver = new_fieldmap_driver();

Builds a Selenium Firefox driver configured to save CSV and PNG downloads
automatically into L</$download_dir>. Called by L</init_fieldmap_tests>; only
needed directly by a test that builds its own session.

=cut

sub new_fieldmap_driver {
	my $profile = Selenium::Firefox::Profile->new;
	$profile->set_preference( 'browser.download.folderList', 2 );
	$profile->set_preference( 'browser.download.dir', $download_dir );
	$profile->set_preference( 'browser.helperApps.neverAsk.saveToDisk', 'application/csv,text/csv,image/png' );
	$profile->set_preference( 'dom.disable_open_during_load', \0 );

	return Selenium::Remote::Driver->new(
		firefox_profile    => $profile,
		base_url           => $ENV{SGN_TEST_SERVER},
		remote_server_addr => $ENV{SGN_REMOTE_SERVER_ADDR} || 'localhost'
	);
}

=head2 init_fieldmap_tests

  my ($t, $f) = init_fieldmap_tests();

  # or, to supply your own session and/or fixture:
  my ($t, $f) = init_fieldmap_tests(t => $t, f => $f);

Builds (or accepts) the browser session and database fixture that the helpers
in this module operate on, registers them, and returns them for the calling
test. The returned list is the same pair that was registered, so the common
case is a single call and no repeated bookkeeping.

When C<t> is not supplied the session is given a driver configured for these
tests by L</new_fieldmap_driver>. When C<t> is supplied it is used as-is: the
caller owns its driver, which is what allows a test to run against a
differently configured browser. The same applies to C<f>.

=cut

sub init_fieldmap_tests {
	my (%args) = @_;

	if (defined $args{t}) {
		$t = $args{t};
	} else {
		$t = SGN::Test::WWW::WebDriver->new();
		$t->driver(new_fieldmap_driver());
	}

	$f = defined $args{f} ? $args{f} : SGN::Test::Fixture->new();

	return ($t, $f);
}

=head2 setup_fieldmap_fixture

  my $spatial_trait_id = setup_fieldmap_fixture($f, 165);

Applies the fixture mutations shared by the field map tests: marks plot
C<CASS_6Genotypes_107> as a control, and stores spatial adjustments for the
given trial. Returns the assayed trait id the adjustments are stored against.

Both operations replace what they own rather than adding to it, so calling this
again - from another test file, or on a database a previous run already touched
- leaves one C<is a control> row, one C<stock_additional_info> row holding
C<{"is_a_control": 1}>, and one spatial adjustment row for the trial.

=cut

sub setup_fieldmap_fixture {
	my ($fixture, $trial_id) = @_;
	$fixture ||= $f;
	$trial_id ||= 165;

	my $schema = $fixture->bcs_schema;

	# Mark plot CASS_6Genotypes_107 as a control. Existing rows for these two
	# properties are removed first: create_stockprops only skips creation when
	# an identical value is already stored, and appends a new ranked row for a
	# differing one. Two stock_additional_info rows would make the plot come
	# back twice from the layout query, so replace rather than add.
	my $plot = $schema->resultset('Stock::Stock')->find({ uniquename => 'CASS_6Genotypes_107' })
		or die "Plot CASS_6Genotypes_107 not found in fixture database";
	my @control_prop_type_ids = map {
		SGN::Model::Cvterm->get_cvterm_row($schema, $_, 'stock_property')->cvterm_id()
	} ('is a control', 'stock_additional_info');
	$schema->resultset('Stock::Stockprop')->search({
		stock_id => $plot->stock_id(),
		type_id  => \@control_prop_type_ids,
	})->delete_all();
	$plot->create_stockprops({
		'is a control'          => 1,
		'stock_additional_info' => '{"is_a_control": 1}',
	});

	# Get an assayed trait id
	my $trait_sth = $fixture->dbh->prepare(<<'EOSQL');
	SELECT DISTINCT pheno.observable_id
	FROM project p
	JOIN nd_experiment_project nep ON p.project_id = nep.project_id
	JOIN nd_experiment_phenotype nep2 ON nep.nd_experiment_id = nep2.nd_experiment_id
	JOIN phenotype pheno ON nep2.phenotype_id = pheno.phenotype_id
	JOIN cvterm ON pheno.observable_id = cvterm.cvterm_id
	WHERE p.project_id = ? AND cvterm.name LIKE 'cass sink leaf%3-phosphoglyceric acid%'
	LIMIT 1;
EOSQL
	$trait_sth->execute($trial_id);
	my ($spatial_trait_id) = $trait_sth->fetchrow_array();
	if (!$spatial_trait_id) {
		die "No assayed trait matching 'cass sink leaf%3-phosphoglyceric acid%' found for trial $trial_id in fixture database";
	}

	# Get all plot uniquenames
	my $plot_sth = $fixture->dbh->prepare(<<'EOSQL');
	SELECT DISTINCT s.uniquename
	FROM project p
	JOIN nd_experiment_project nep ON p.project_id = nep.project_id
	JOIN nd_experiment_stock nes ON nep.nd_experiment_id = nes.nd_experiment_id
	JOIN stock s ON nes.stock_id = s.stock_id
	JOIN cvterm t ON s.type_id = t.cvterm_id
	WHERE p.project_id = ? AND t.name = 'plot';
EOSQL
	$plot_sth->execute($trial_id);

	# Assign spatial adjustments to each plot
	my %spatial_adj;
	while (my ($plot_uniquename) = $plot_sth->fetchrow_array()) {
		$spatial_adj{$plot_uniquename} = { "$spatial_trait_id" => 5.0 };
	}
	$spatial_adj{'CASS_6Genotypes_103'} = { "$spatial_trait_id" => -5.0 };

	# Store spatial adjustments for the trial
	my $spatial_cvterm = SGN::Model::Cvterm->get_cvterm_row($fixture->bcs_schema, 'spatially_corrected_trait_adjustments_json', 'project_property');
	$fixture->bcs_schema->resultset('Project::Projectprop')->search({
		project_id => $trial_id,
		type_id    => $spatial_cvterm->cvterm_id(),
	})->delete_all();
	$fixture->bcs_schema->resultset('Project::Projectprop')->create({
		project_id => $trial_id,
		type_id    => $spatial_cvterm->cvterm_id(),
		value      => encode_json(\%spatial_adj),
		rank       => 0,
	});

	return $spatial_trait_id;
}

=head2 reset_trial_layout_state

  reset_trial_layout_state($f, 165);

Clears the stored display state of a trial so that a test can assert the
widget's defaults without depending on which other file ran first.

Two different stores have to be cleared:

=over 4

=item * The layout display options (C<plot_layout>, C<plot_color_var>,
C<plot_label_var>, C<plot_label_size>, the invert flags and the four border
selections) are kept in each plot's C<stock_additional_info> JSON blob. There
are no C<project_property> cvterms for them, so they are removed from the blob
and any other keys in it - such as C<is_a_control> - are left alone.

=item * The north arrow angle, the secondary axis labels and values, and the
axis orientation are stored as C<project_property> rows, which are deleted.

=back

=cut

sub reset_trial_layout_state {
	my ($fixture, $trial_id) = @_;
	$fixture ||= $f;
	$trial_id ||= 165;

	my @layout_keys = qw(
		plot_layout plot_color_var plot_label_var plot_label_size
		invert_row_checkmark invert_col_checkmark
		top_border_selection bottom_border_selection
		left_border_selection right_border_selection
	);
	my %is_layout_key = map { $_ => 1 } @layout_keys;

	my $schema = $fixture->bcs_schema;
	my $dbh = $fixture->dbh;
	my $additional_info_cvterm = SGN::Model::Cvterm->get_cvterm_row($schema, 'stock_additional_info', 'stock_property');

	# EXISTS keeps this to one row per stockprop even when a plot takes part in
	# several experiments of the same trial.
	my $sth = $dbh->prepare(<<'EOSQL');
SELECT sp.stockprop_id, sp.value
FROM stockprop sp
WHERE sp.type_id = ?
  AND EXISTS (
    SELECT 1
    FROM nd_experiment_stock nes
    JOIN nd_experiment_project nep ON nep.nd_experiment_id = nes.nd_experiment_id
    WHERE nes.stock_id = sp.stock_id AND nep.project_id = ?
  )
EOSQL
	$sth->execute($additional_info_cvterm->cvterm_id(), $trial_id);

	my (@update_ids, @update_values, @delete_ids);
	while (my ($stockprop_id, $value) = $sth->fetchrow_array()) {
		next unless defined $value && length $value;
		my $info = eval { decode_json($value) };
		next unless $info && ref $info eq 'HASH';

		my $changed = 0;
		for my $key (keys %$info) {
			next unless $is_layout_key{$key};
			delete $info->{$key};
			$changed = 1;
		}
		next unless $changed;

		if (keys %$info) {
			push @update_ids, $stockprop_id;
			push @update_values, encode_json($info);
		} else {
			push @delete_ids, $stockprop_id;
		}
	}

	if (@update_ids) {
		my $update = $dbh->prepare('UPDATE stockprop SET value = ? WHERE stockprop_id = ?');
		$update->execute($update_values[$_], $update_ids[$_]) for 0 .. $#update_ids;
	}
	if (@delete_ids) {
		my $delete = $dbh->prepare('DELETE FROM stockprop WHERE stockprop_id = ?');
		$delete->execute($_) for @delete_ids;
	}

	for my $cvterm_name (qw(
		north_arrow_angle
		secondary_x_axis_label secondary_y_axis_label
		secondary_x_axis_values secondary_y_axis_values
		x_axis_orientation y_axis_orientation
	)) {
		my $cvterm = SGN::Model::Cvterm->get_cvterm_row($schema, $cvterm_name, 'project_property');
		next unless $cvterm;
		$schema->resultset('Project::Projectprop')->search({
			project_id => $trial_id,
			type_id    => $cvterm->cvterm_id(),
		})->delete_all();
	}

	return;
}

# Grid cell dimensions and label positioning offsets (in SVG units/pixels)
my $CELL_SIZE                       = 52;
my $CELL_HALF                       = 25;
my $LABEL_Y_OFFSET                  = 30;
my $LABEL_Y_OFFSET_STAGGERED_TOP    = 20;
my $LABEL_Y_OFFSET_STAGGERED_BOTTOM = 40;

# Axis layout offsets relative to grid bounds
my $X_VAL_TOP_OFFSET_Y    = -10;
my $X_VAL_BOTTOM_OFFSET_Y = 20;
my $Y_VAL_LEFT_OFFSET_X   = -20;
my $Y_VAL_RIGHT_OFFSET_X  = 20;

# Secondary axis layout offsets relative to grid bounds
my $SEC_X_LABEL_TOP_OFFSET_Y    = -42;
my $SEC_X_LABEL_BOTTOM_OFFSET_Y = 52;
my $SEC_Y_LABEL_LEFT_OFFSET_X   = -60;
my $SEC_Y_LABEL_RIGHT_OFFSET_X  = 60;
my $SEC_X_VAL_TOP_OFFSET_Y      = -26;
my $SEC_X_VAL_BOTTOM_OFFSET_Y   = 36;
my $SEC_Y_VAL_LEFT_OFFSET_X     = -40;
my $SEC_Y_VAL_RIGHT_OFFSET_X    = 40;

# Plot fill colors
our $border_fill     = '#ecefef';
our $even_block_fill = '#c7e9b4';
our $odd_block_fill  = '#41b6c4';
our $check_fill      = '#6a5acd';
our $overlap_fill    = '#000000';
our $overlap_stroke  = '#ff0000';
our @palette = (
	'#8dd3c7', '#ffffb3', '#bebada', '#fb8072', '#80b1d3',
	'#fdb462', '#b3de69', '#fccde5', '#d9d9d9', '#bc80bd',
	'#ccebc5', '#ffed6f'
);

# -----------------------------------------------------------------------------
# SVG & Field Map Helper Functions
# -----------------------------------------------------------------------------

# Dispatch synthetic MouseEvents with client coordinates to an element found via XPath
sub _dispatch_mouse_events {
	my ($xpath, @events) = @_;
	$t->driver->execute_script(q{
		const el = document.evaluate(arguments[0], document, null, XPathResult.FIRST_ORDERED_NODE_TYPE, null).singleNodeValue;
		if (!el) return;
		const target = el.querySelector('rect') || el;
		const b = target.getBoundingClientRect();
		const clientX = b.left + b.width / 2;
		const clientY = b.top + b.height / 2;
		for (const evt of arguments[1]) {
			target.dispatchEvent(new MouseEvent(evt, { clientX: clientX, clientY: clientY, bubbles: true }));
		}
	}, $xpath, \@events);
}

# Find an SVG <text> element matching the given text, optional (x, y) coordinates, and font-size
sub find_svg_text_ok {
	my ($text, $x, $y, $font_size) = @_;

	my $xpath = '//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="text" and text()="' . $text . '"';
	$xpath .= ' and @x="' . $x . '" and @y="' . $y . '"' if (defined $x && defined $y);
	$xpath .= ' and @font-size="' . $font_size . '"' if defined $font_size;
	$xpath .= ']';

	my $desc = "Find text element '$text'";
	$desc .= " at ($x,$y)" if (defined $x && defined $y);
	$desc .= " with font size $font_size" if defined $font_size;

	return $t->find_element_ok($xpath, 'xpath', $desc);
}

# Find a plot cell <rect> in the SVG by translated pixel coordinates and optional fill color
sub find_svg_square_ok {
	my ($x, $y, $fill) = @_;
	my $xpath = defined $fill ? 
		'//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(' . $x . ', ' . $y . ')"]/*[local-name()="rect" and @fill="' . $fill . '"]' : 
		'//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(' . $x . ', ' . $y . ')"]';
	return $t->find_element_ok($xpath, 'xpath', "Find plot square at ($x,$y)" . (defined $fill ? " with fill '$fill'" : ""));
}

# Click a plot cell <rect> in the SVG by translated pixel coordinates
sub click_svg_square_ok {
	my ($x, $y) = @_;
	my $xpath = '//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(' . $x . ', ' . $y . ')"]/*[local-name()="rect"]';
	return $t->click_ok($xpath, 'xpath', "Click plot square at ($x,$y)");
}

# Convert grid (col, row) 0-indexed column and row positions into SVG pixel offsets
sub cell_pos {
	my ($col, $row) = @_;
	return ($col * $CELL_SIZE, $row * $CELL_SIZE);
}

# Convenience wrapper to verify a plot cell at grid (col, row) with optional fill color
sub find_plot_cell_ok {
	my ($col, $row, $fill) = @_;
	my ($x, $y) = cell_pos($col, $row);
	return find_svg_square_ok($x, $y, $fill);
}

# Convenience wrapper to click a plot cell at grid (col, row)
sub click_plot_cell_ok {
	my ($col, $row) = @_;
	my ($x, $y) = cell_pos($col, $row);
	return click_svg_square_ok($x, $y);
}

# Dispatch double-click mouse events on a plot cell at grid (col, row)
sub double_click_plot_cell_ok {
	my ($col, $row) = @_;
	my $xpath = plot_cell_xpath($col, $row);
	_dispatch_mouse_events($xpath, 'mousedown', 'mouseup', 'click', 'mousedown', 'mouseup', 'click', 'dblclick');
}

# Convenience wrapper to verify an overlapping plot cell at grid (col, row)
sub find_overlapping_cell_ok {
	my ($col, $row) = @_;
	my ($x, $y) = cell_pos($col, $row);
	my $xpath = '//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(' . $x . ', ' . $y . ')"]/*[local-name()="rect" and @fill="' . $overlap_fill . '" and @stroke="' . $overlap_stroke . '"]';
	return $t->find_element_ok($xpath, 'xpath', "Find overlapping plot square at grid ($col,$row) translated ($x,$y) with black fill and red stroke");
}

# Construct the XPath expression locating the SVG plot cell group at grid (col, row)
sub plot_cell_xpath {
	my ($col, $row) = @_;
	my ($x, $y) = cell_pos($col, $row);
	return '//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="g" and @transform="translate(' . $x . ', ' . $y . ')"]';
}

# Trigger mouse hover events (mouseover, mouseenter) on an element found via XPath
sub hover_element {
	my ($xpath) = @_;
	_dispatch_mouse_events($xpath, 'mouseover', 'mouseenter');
}

# Trigger mouse leave events (mouseout, mouseleave) on an element found via XPath
sub unhover_element {
	my ($xpath) = @_;
	_dispatch_mouse_events($xpath, 'mouseout', 'mouseleave');
}

# Convenience wrapper to trigger mouse hover events on a plot cell at grid (col, row)
sub hover_plot_cell {
	my ($col, $row) = @_;
	hover_element(plot_cell_xpath($col, $row));
}

# Convenience wrapper to trigger mouse leave events on a plot cell at grid (col, row)
sub unhover_plot_cell {
	my ($col, $row) = @_;
	unhover_element(plot_cell_xpath($col, $row));
}

# Issue a synthetic click on an element by dispatching mouse events
sub click_synthetic {
	my ($xpath) = @_;
	_dispatch_mouse_events($xpath, 'mousedown', 'mouseup', 'click');
}

# Verify plot label text at grid (col, row), handling standard or staggered (even/odd col) vertical offsets
sub find_plot_label_ok {
	my ($text, $col, $row, %opts) = @_;
	my $font_size = $opts{font_size};
	my $y_offset = $opts{staggered} ?
		($col % 2 == 0 ? $LABEL_Y_OFFSET_STAGGERED_TOP : $LABEL_Y_OFFSET_STAGGERED_BOTTOM) :
		$LABEL_Y_OFFSET;
	my $x = $col * $CELL_SIZE + $CELL_HALF;
	my $y = $row * $CELL_SIZE + $y_offset;
	return find_svg_text_ok($text, $x, $y, $font_size);
}

# Verify X axis column tick value text at top or bottom
sub find_x_val_ok {
	my ($text, $col, $num_rows, $side) = @_;
	my $x = $col * $CELL_SIZE + $CELL_HALF;
	my $grid_h = defined $num_rows ? $num_rows * $CELL_SIZE : 0;
	my $y = ($side eq 'top') ? $X_VAL_TOP_OFFSET_Y : ($grid_h + $X_VAL_BOTTOM_OFFSET_Y);
	return find_svg_text_ok($text, $x, $y);
}

# Verify Y axis row tick value text at left or right
sub find_y_val_ok {
	my ($text, $row, $num_cols, $side) = @_;
	my $grid_w = defined $num_cols ? $num_cols * $CELL_SIZE : 0;
	my $x = ($side eq 'left') ? $Y_VAL_LEFT_OFFSET_X : ($grid_w + $Y_VAL_RIGHT_OFFSET_X);
	my $y = $row * $CELL_SIZE + $LABEL_Y_OFFSET;
	return find_svg_text_ok($text, $x, $y);
}

# Verify secondary X axis label text (centered horizontally at top or bottom)
sub find_sec_x_label_ok {
	my ($text, $num_cols, $num_rows, $side) = @_;
	my $grid_w = $num_cols * $CELL_SIZE;
	my $grid_h = $num_rows * $CELL_SIZE;
	my $x = $grid_w / 2;
	my $y = ($side eq 'top') ? $SEC_X_LABEL_TOP_OFFSET_Y : ($grid_h + $SEC_X_LABEL_BOTTOM_OFFSET_Y);
	return find_svg_text_ok($text, $x, $y);
}

# Verify secondary Y axis label text (centered vertically at left or right)
sub find_sec_y_label_ok {
	my ($text, $num_cols, $num_rows, $side) = @_;
	my $grid_w = $num_cols * $CELL_SIZE;
	my $grid_h = $num_rows * $CELL_SIZE;
	my $x = ($side eq 'left') ? $SEC_Y_LABEL_LEFT_OFFSET_X : ($grid_w + $SEC_Y_LABEL_RIGHT_OFFSET_X);
	my $y = $grid_h / 2;
	return find_svg_text_ok($text, $x, $y);
}

# Verify secondary X axis column tick value text at top or bottom
sub find_sec_x_val_ok {
	my ($text, $col, $num_rows, $side) = @_;
	my $x = $col * $CELL_SIZE + $CELL_HALF;
	my $grid_h = defined $num_rows ? $num_rows * $CELL_SIZE : 0;
	my $y = ($side eq 'top') ? $SEC_X_VAL_TOP_OFFSET_Y : ($grid_h + $SEC_X_VAL_BOTTOM_OFFSET_Y);
	return find_svg_text_ok($text, $x, $y);
}

# Verify secondary Y axis row tick value text at left or right
sub find_sec_y_val_ok {
	my ($text, $row, $num_cols, $side) = @_;
	my $grid_w = defined $num_cols ? $num_cols * $CELL_SIZE : 0;
	my $x = ($side eq 'left') ? $SEC_Y_VAL_LEFT_OFFSET_X : ($grid_w + $SEC_Y_VAL_RIGHT_OFFSET_X);
	my $y = $row * $CELL_SIZE + $LABEL_Y_OFFSET;
	return find_svg_text_ok($text, $x, $y);
}

# Open the Change Dimensions modal and apply new column and row dimensions
sub set_dimensions {
	my ($columns, $rows, $filler_accession, $preserve_gaps) = @_;
	$t->click_ok('//button[@title="Change Dimensions"]', 'xpath', 'Click Change Dimensions button');
	if (defined $columns) {
		$t->send_keys_ok('//label[contains(text(),"Columns")]/following-sibling::input', 'xpath', $columns, "Set Columns input to $columns", clear => 1);
	}
	if (defined $rows) {
		$t->send_keys_ok('//label[contains(text(),"Rows")]/following-sibling::input', 'xpath', $rows, "Set Rows input to $rows", clear => 1);
	}
	if (defined $filler_accession) {
		$t->send_keys_ok('//div[contains(@class,"show")]//label[contains(text(),"Filler Accession")]/following-sibling::div//input', 'xpath', $filler_accession, "Set Filler Accession input to $filler_accession", clear => 1);
	}
	if (defined $preserve_gaps){
		my $preserve_gaps_xpath = '//label[contains(text(),"Preserve gaps between plots")]/input';
		my $preserve_gaps_selected = $t->find_element($preserve_gaps_xpath, 'xpath', 'Find preserve gaps checkbox')->is_selected();
		if ($preserve_gaps && !$preserve_gaps_selected) {
			$t->click_ok($preserve_gaps_xpath, 'xpath', 'Check Preserve gaps between plots');
		}
		elsif (!$preserve_gaps && $preserve_gaps_selected){
			$t->click_ok($preserve_gaps_xpath, 'xpath', 'Uncheck Preserve gaps between plots');
		}
	}
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Apply")]', 'xpath', 'Click Apply button');
}

# Open the Change Secondary Axis modal and configure labels and comma-separated axis values
sub set_secondary_axis {
	my ($x_label, $y_label, $x_values, $y_values) = @_;
	$t->click_ok('//button[@title="Change Secondary Axis"]', 'xpath', 'Click Change Secondary Axis button');
	$t->send_keys_ok('//label[contains(text(),"Secondary X Axis Label")]/following-sibling::input', 'xpath', $x_label, "Enter new secondary x axis label", clear => 1);
	$t->send_keys_ok('//label[contains(text(),"Secondary Y Axis Label")]/following-sibling::input', 'xpath', $y_label, "Enter new secondary y axis label", clear => 1);
	$t->send_keys_ok('//label[contains(text(),"Secondary X Axis Values")]/following-sibling::input', 'xpath', $x_values, "Enter new secondary x axis values", clear => 1);
	$t->send_keys_ok('//label[contains(text(),"Secondary Y Axis Values")]/following-sibling::input', 'xpath', $y_values, "Enter new secondary y axis values", clear => 1);
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Apply")]', 'xpath', 'Click Apply button');
}

# Open the Change Secondary Axis modal, clear all inputs using clear_ok, and apply
sub clear_secondary_axis {
	$t->click_ok('//button[@title="Change Secondary Axis"]', 'xpath', 'Click Change Secondary Axis button');
	$t->clear_ok('//label[contains(text(),"Secondary X Axis Label")]/following-sibling::input', 'xpath', 'Clear secondary x axis label');
	$t->clear_ok('//label[contains(text(),"Secondary Y Axis Label")]/following-sibling::input', 'xpath', 'Clear secondary y axis label');
	$t->clear_ok('//label[contains(text(),"Secondary X Axis Values")]/following-sibling::input', 'xpath', 'Clear secondary x axis values');
	$t->clear_ok('//label[contains(text(),"Secondary Y Axis Values")]/following-sibling::input', 'xpath', 'Clear secondary y axis values');
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Apply")]', 'xpath', 'Click Apply button to clear secondary axis');
}

# Select a view from the "Select Layout View" dropdown (e.g. Field Layout or Assayed Trait)
sub set_layout_view {
	my ($view_option_text_or_value) = @_;
	my $xpath = '//label[contains(text(),"Select Layout View:")]/following-sibling::select//option[normalize-space(text())="' . $view_option_text_or_value . '" or @value="' . $view_option_text_or_value . '"]';
	$t->click_option_ok($xpath, 'xpath', "Select Layout View '$view_option_text_or_value'");
	$t->wait_for_working_dialog();
}

# Select a coloring option from the "Color By:" dropdown
sub set_color_by {
	my ($color_by) = @_;
	$t->click_option_ok('//label[contains(text(),"Color By:")]/following-sibling::select/option[@value="' . $color_by . '"]', 'xpath', "Select Color By '$color_by'");
}

# Select a labeling option from the "Label By:" dropdown
sub set_label_by {
	my ($label_by) = @_;
	$t->click_option_ok('//label[contains(text(),"Label By:")]/following-sibling::select/option[@value="' . $label_by . '"]', 'xpath', "Select Label By '$label_by'");
}

# Set the plot label font size
sub set_label_size {
	my ($size) = @_;
	$t->send_keys_ok('//label[contains(text(),"Label Size:")]/following-sibling::input', 'xpath', $size, "Set Label Size to $size", clear => 1);
}

# Verify that the north arrow compass SVG has the expected rotation angle (in degrees)
sub find_north_arrow_ok {
	my ($rotation) = @_;
	my $xpath = '//*[@id="fieldmap_north_arrow"]//*[local-name()="svg" and contains(@style, "rotate(' . $rotation . 'deg)")]';
	return $t->find_element_ok($xpath, 'xpath', "Find north arrow with rotation $rotation degrees");
}

# Enter a custom north arrow angle (in degrees)
sub set_north_arrow_angle {
	my ($angle) = @_;
	$t->send_keys_ok('//label[contains(text(),"North Angle")]/following-sibling::input', 'xpath', $angle, "Set North Angle to $angle degrees", clear => 1);
}

# Retrieve the current SVG pan (x, y) and zoom scale via browser execution
sub get_svg_transform {
	return $t->driver->execute_script(q{
		const el = document.getElementById(arguments[0]);
		if (!el) return null;
		const style = el.style.transform || el.getAttribute('style') || '';

		let x = 0;
		let y = 0;
		const translateMatch = style.match(/translate\(\s*([-\d\.]+)(?:px)?(?:\s*,\s*([-\d\.]+)(?:px)?)?\s*\)/i);
		if (translateMatch) {
			x = parseFloat(translateMatch[1]) || 0;
			y = translateMatch[2] !== undefined ? (parseFloat(translateMatch[2]) || 0) : 0;
		}

		let zoom = 1;
		const scaleMatch = style.match(/scale\(\s*([-\d\.]+)\s*\)/i);
		if (scaleMatch) {
			zoom = parseFloat(scaleMatch[1]) || 1;
		}

		if (translateMatch || scaleMatch) {
			return { x: x, y: y, zoom: zoom };
		}
		return null;
	}, $svg_id);
}

# Dispatch a synthetic mouse wheel event on the SVG container to simulate zooming
sub mouse_wheel_zoom {
	my ($delta_y) = @_;
	$t->driver->execute_script(q{
		const el = document.getElementById('fieldmap_chart_svg').parentElement;
		const rect = el.getBoundingClientRect();
		const evt = new WheelEvent('wheel', {
			deltaY: arguments[0],
			clientX: rect.left + rect.width / 2,
			clientY: rect.top + rect.height / 2,
			bubbles: true,
			cancelable: true
		});
		el.dispatchEvent(evt);
	}, $delta_y);
}

# Dispatch synthetic mousedown, mousemove, and mouseup events to simulate panning
sub drag_svg {
	my ($dx, $dy) = @_;
	$t->driver->execute_script(q{
		const el = document.getElementById('fieldmap_chart_svg').parentElement;
		const rect = el.getBoundingClientRect();
		const startX = rect.left + 100;
		const startY = rect.top + 100;
		const endX = startX + arguments[0];
		const endY = startY + arguments[1];

		el.dispatchEvent(new MouseEvent('mousedown', { clientX: startX, clientY: startY, button: 0, buttons: 1, bubbles: true }));
		el.dispatchEvent(new MouseEvent('mousemove', { clientX: endX, clientY: endY, button: 0, buttons: 1, bubbles: true }));
		el.dispatchEvent(new MouseEvent('mouseup', { clientX: endX, clientY: endY, button: 0, buttons: 0, bubbles: true }));
	}, $dx, $dy);
}

# Persistent window.open handler that captures URL, features, and stubs win.print()
sub setup_window_open_handler {
	$t->driver->execute_script(q{
		if (!window.__customOpenInstalled) {
			window.__customOpenInstalled = true;
			const realOpen = window.open;
			window.open = function(url, target, features) {
				window.__lastOpenedUrl = url;
				window.__lastOpenedFeatures = features;
				const win = realOpen.call(window, url, target, features);
				if (win) {
					try {
						win.print = function() {
							window.__printCalled = true;
						};
					} catch (e) {}
				}
				return win;
			};
		}
	});
}

# Verify Print Fieldmap button, alert text, print preview window, and print() invocation
sub test_print_field_map_ok {
	my ($expected_title) = @_;
	$expected_title ||= 'Field Map View';

	setup_window_open_handler();
	$t->driver->execute_script(q{
		window.__printCalled = false;
		window.__lastOpenedFeatures = null;
	});

	my $orig_handle = $t->driver->get_current_window_handle();
	my @handles_before = @{$t->driver->get_window_handles()};

	$t->click_ok('//button[@title="Print Fieldmap"]', 'xpath', 'Click Print Fieldmap toolbar button');

	my $alert_text = $t->get_alert_text();
	is(
		$alert_text,
		"You may need to change print settings - such as page size, margins, and scaling - to get the fieldmap to display properly in the print preview. Select \"Background graphics\" to ensure the legend includes colors.",
		'Verify print settings alert text'
	);
	$t->accept_alert_ok('Accept print settings instruction alert');

	# Verify window features passed to window.open
	my $features = $t->driver->execute_script('return window.__lastOpenedFeatures;');
	is($features, 'width=800,height=600', 'Verify window.open called with width=800,height=600');

	# Wait for print preview window to open
	my $has_new_window = eval {
		wait_until {
			scalar(@{$t->driver->get_window_handles()}) > scalar(@handles_before);
		} timeout => 5;
	};
	ok($has_new_window, 'Print preview window was opened');

	if ($has_new_window) {
		my @handles_after = @{$t->driver->get_window_handles()};
		my ($new_handle) = grep { $_ ne $orig_handle } @handles_after;
		if ($new_handle) {
			$t->driver->switch_to_window($new_handle);

			# Verify document title
			ok((wait_until {
				my $title = eval { $t->driver->get_title() };
				return $title && $title eq 'Print Field Map';
			} timeout => 5), 'Print window has title "Print Field Map"');

			# Verify <h1> heading
			$t->find_element_ok(
				'//h1[normalize-space()="' . $expected_title . '"]',
				'xpath',
				"Print window displays expected header '$expected_title'"
			);

			# Verify legend and SVG are present in the print window
			$t->find_element_ok('//*[@id="legend_list"]', 'xpath', 'Print window contains legend list');
			$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Print window contains fieldmap chart SVG');
			$t->find_element_ok(
				'//*[local-name()="svg" and @id="' . $svg_id . '"]//*[local-name()="rect"]',
				'xpath',
				'Print window SVG contains plot rect elements'
			);

			if ($expected_title ne 'Field Map View') {
				$t->find_element_ok(
					'//*[@id="legend_list"]//div[contains(@style,"linear-gradient")]',
					'xpath',
					'Print window contains gradient bar for heatmap'
				);
			}

			# Switch back to orig_handle to verify print() was called
			$t->driver->switch_to_window($orig_handle);
			ok((wait_until {
				$t->driver->execute_script('return !!window.__printCalled;');
			} timeout => 5, interval => 0.2), 'Verify print() was invoked on printWindow');

			# Switch back to new_handle to close it cleanly
			$t->driver->switch_to_window($new_handle);
			$t->driver->close();
			$t->driver->switch_to_window($orig_handle);
		}
	}
}

# Verify Heatmap PNG image download: button click, canvas rasterization, anchor attributes, and file on disk
sub test_download_heatmap_image_ok {
	my ($expected_label) = @_;

	# Clean up any existing heatmap PNG files
	if (opendir(my $dh, $download_dir)) {
		while (my $f = readdir($dh)) {
			if ($f =~ /_heatmap\.png$/) {
				unlink "$download_dir/$f";
			}
		}
		closedir($dh);
	}

	# Intercept HTMLAnchorElement.prototype.click in browser to capture download attributes
	$t->driver->execute_script(q{
		window.__lastHeatmapDownload = null;
		if (!window.__heatmapDownloadSpyInstalled) {
			window.__heatmapDownloadSpyInstalled = true;
			const origClick = HTMLAnchorElement.prototype.click;
			HTMLAnchorElement.prototype.click = function() {
				if (this.download && this.download.indexOf('_heatmap.png') !== -1) {
					window.__lastHeatmapDownload = {
						download: this.download,
						hrefPrefix: this.href ? this.href.substring(0, 30) : '',
						hrefLength: this.href ? this.href.length : 0
					};
				}
				return origClick.apply(this, arguments);
			};
		}
	});

	$t->click_ok(
		'//button[contains(text(),"Download Heatmap Image")]',
		'xpath',
		"Click Download Heatmap Image button for '$expected_label'"
	);

	# Wait for asynchronous image.onload, canvas drawing, and download link click
	ok((wait_until {
		my $info = $t->driver->execute_script('return window.__lastHeatmapDownload;');
		return defined $info && $info->{hrefLength} > 100;
	} timeout => 15, interval => 0.5), "Wait for heatmap image download data to be generated for '$expected_label'");

	my $dl_info = $t->driver->execute_script('return window.__lastHeatmapDownload;');
	is($dl_info->{download}, "${expected_label}_heatmap.png", "Verify download filename attribute is '${expected_label}_heatmap.png'");
	like($dl_info->{hrefPrefix}, qr{^data:image/png;base64,}, 'Verify download data URL has image/png base64 prefix');
	cmp_ok($dl_info->{hrefLength}, '>', 1000, 'Verify PNG data URL payload is non-trivial (>1000 chars)');

	# Wait for file to be written to disk in download directory
	my $found_file = '';
	ok((wait_until {
		if (opendir(my $dh, $download_dir)) {
			my @matches = grep { /_heatmap\.png$/ } readdir($dh);
			closedir($dh);
			if (@matches) {
				my $candidate = "$download_dir/$matches[0]";
				if (-s $candidate > 0) {
					$found_file = $candidate;
					return 1;
				} else {
					warn "Found heatmap PNG file '$candidate' but it is empty";
				}
			} else {
				warn "No heatmap PNG files found in download directory '$download_dir'";
			}
		} else {
			warn "Could not open download directory '$download_dir': $!";
		}
		return 0;
	} timeout => 15, interval => 0.5), "Verify heatmap PNG file was downloaded to disk for '$expected_label'");

	if ($found_file && -e $found_file) {
		open my $fh, '<:raw', $found_file or die "Could not open downloaded file '$found_file': $!";
		read($fh, my $magic, 8);
		close $fh;
		is($magic, "\x89PNG\r\n\x1a\n", "Verify file '$found_file' has valid PNG magic header bytes");
		unlink $found_file or warn "Could not unlink '$found_file': $!";
	}
}

my $all_checkbox_labels = [
	'Accession Name',
	'Plot Name',
	'Seedlot Name',
	'Plot ID',
	'Plot Number',
	'Family',
	'Cross'
];

# Open the CSV download modal, select requested columns, trigger download, and verify CSV content
sub download_spatial_layout_ok {
	my ($filename, $expected_filepath, $checkboxes, $trigger_xpath, $border_label) = @_;
	$checkboxes ||= $all_checkbox_labels;
	$border_label ||= "Border";
	$trigger_xpath ||= '//button[@title="Download Spatial Layout (CSV)"]';

	my $file_path = "$download_dir/$filename";
	if (-e $file_path) {
		unlink $file_path or die "Could not delete existing file '$file_path': $!";
	}

	$t->click_ok($trigger_xpath, 'xpath', 'Click Download Spatial Layout button');

	foreach my $label (@$all_checkbox_labels) {
		my $element = $t->find_element_ok('//div[contains(@class,"show")]//label[contains(text(),"' . $label . '")]/input', 'xpath', "Find checkbox for '$label'");
		if ( grep { $_ eq $label } @$checkboxes ){
			ok($element->click(), "Enable checkbox for '$label'") unless $element->is_selected();
		} else {
			ok($element->click(), "Disable checkbox for '$label'") if $element->is_selected();
		}
	}

	$t->click_option_ok('//label[contains(text(),"Border Label:")]/following-sibling::select/option[@value="' . $border_label . '"]', 'xpath', "Select Border Label=$border_label");
	$t->click_ok('//div[contains(@class,"show")]//button[contains(text(),"Download CSV")]', 'xpath', 'Click Download CSV button');

	ok((wait_until {
		-e $file_path;
	} timeout => 15, interval => 1), "Wait for file '$filename' to be downloaded");

	my $expected_content = do {
		open my $fh, '<', $expected_filepath or die "Could not open expected file '$expected_filepath': $!";
		local $/;
		<$fh>;
	};

	my $actual_content = do {
		open my $fh, '<', $file_path or die "Could not open downloaded file '$file_path': $!";
		local $/;
		<$fh>;
	};

	is($actual_content, $expected_content, "Check that downloaded file content matches expected content");
}

# Programmatically create a trial with specific stock type (cross or family_name) using CXGN::Trial::TrialCreate
sub create_test_trial {
	my ($trial_name, %opts) = @_;
	my $stock_type = $opts{stock_type} || 'accessions';
	my $stock_cvterm_name = ($stock_type eq 'cross' || $stock_type eq 'family_name') ? $stock_type : 'accession';
	my $stock_names = $opts{stocks} || [];
	my $intercrop_stocks = $opts{intercrop_stocks} || [];

	my $stock_type_cvterm = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, $stock_cvterm_name, 'stock_type');
	my $organism = $f->bcs_schema->resultset('Organism::Organism')->first();

	my %created_stocks;
	for my $sname (@$stock_names, @$intercrop_stocks) {
		$created_stocks{$sname} = $f->bcs_schema->resultset('Stock::Stock')->find_or_create({
			uniquename  => $sname,
			name        => $sname,
			type_id     => $stock_type_cvterm->cvterm_id,
			organism_id => $organism->organism_id,
		});
	}

	my $design = $opts{design} || {
		1 => { plot_name => "${trial_name}_Plot_101", stock_name => $stock_names->[0], plot_number => 101, block_number => 1, rep_number => 1, row_number => 1, col_number => 1, is_a_control => 0 },
		2 => { plot_name => "${trial_name}_Plot_102", stock_name => $stock_names->[1], plot_number => 102, block_number => 1, rep_number => 1, row_number => 1, col_number => 2, is_a_control => 0 },
		3 => { plot_name => "${trial_name}_Plot_201", stock_name => $stock_names->[2], plot_number => 201, block_number => 2, rep_number => 1, row_number => 2, col_number => 1, is_a_control => 0 },
		4 => { plot_name => "${trial_name}_Plot_202", stock_name => $stock_names->[3], plot_number => 202, block_number => 2, rep_number => 1, row_number => 2, col_number => 2, is_a_control => 0 },
	};

	my ($user_id) = eval { $f->dbh->selectrow_array("SELECT sp_person_id FROM sgn_people.sp_person WHERE username = 'janedoe'") };
	if (!defined $user_id) {
		die "User 'janedoe' not found in fixture database";
	}

	my $trial_type_cvterm = eval { SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'phenotyping_trial', 'project_type') }
		|| $f->bcs_schema->resultset('Cv::Cvterm')->search({ name => 'phenotyping_trial' })->first;
	my $trial_type_id = $trial_type_cvterm ? $trial_type_cvterm->cvterm_id : undef;

	my $trial_create = CXGN::Trial::TrialCreate->new({
		chado_schema      => $f->bcs_schema,
		dbh               => $f->dbh,
		owner_id          => $user_id,
		operator          => 'janedoe',
		trial_year        => '2024',
		trial_description => $opts{description} || "Fieldmap test trial for $stock_type",
		trial_location    => 'test_location',
		program           => 'test',
		trial_name        => $trial_name,
		design_type       => 'CRD',
		trial_type        => $trial_type_id,
		trial_stock_type  => $stock_type,
		design            => $design,
	});

	my $save = $trial_create->save_trial();
	die "Error creating $stock_type trial: " . ($save->{error} || 'unknown error') if $save->{error} || !$save->{trial_id};
	my $trial_id = $save->{trial_id};

	my $trial_stock_type_cvterm = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'trial_stock_type', 'project_property');
	$f->bcs_schema->resultset('Project::Projectprop')->update_or_create({
		project_id => $trial_id,
		type_id    => $trial_stock_type_cvterm->cvterm_id,
		value      => $stock_type,
		rank       => 0,
	});

	if (my $intercrop_map = $opts{intercrop_mapping}) {
		my $additional_info_cvterm = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'stock_additional_info', 'stock_property');
		for my $plot_name (keys %$intercrop_map) {
			my $plot_stock = $f->bcs_schema->resultset('Stock::Stock')->find({ uniquename => $plot_name });
			next unless $plot_stock;

			my @intercrop_list;
			for my $iname (@{$intercrop_map->{$plot_name}}) {
				my $istock = $created_stocks{$iname};
				push @intercrop_list, {
					germplasmName => $iname,
					germplasmDbId => $istock->stock_id . "",
				};
			}

			$f->bcs_schema->resultset('Stock::Stockprop')->update_or_create({
				type_id  => $additional_info_cvterm->cvterm_id,
				stock_id => $plot_stock->stock_id,
				rank     => 0,
				value    => encode_json({
					intercropGermplasm => \@intercrop_list,
				}),
			}, { key => 'stockprop_c1' });
		}
	}

	my $trial_layout = CXGN::Trial::TrialLayout->new({
		schema          => $f->bcs_schema,
		trial_id        => $trial_id,
		experiment_type => 'field_layout',
	});

	return $trial_id;
}

=head2 cassava_demo_layout

  my $plots = cassava_demo_layout('FM_LR_');

Returns the plot specification of the fixture's cassava trial as a data
structure: 19 plots in three blocks, laid out over a 3 row by 7 column grid
with two empty cells at the end of the first row. Block is the hundreds digit
of the plot number, every plot is in replicate 1, and plot 107 is the check.

C<$prefix> is prepended to each plot number to name the plot, so several trials
built from this layout can coexist in one database without sharing stocks.

This exists so that a test can create a trial with this geometry for itself
instead of depending on the fixture trial and whatever state an earlier run
left it in. See L</create_trial_from_plots>.

=cut

sub cassava_demo_layout {
	my ($prefix) = @_;
	$prefix = 'Plot_' unless defined $prefix;

	# [ plot_number, block, row, col, accession ], all in replicate 1
	my @spec = (
		[ 103, 1, 1, 1, 'IITA-TMS-IBA980581' ],
		[ 104, 1, 1, 2, 'IITA-TMS-IBA980002' ],
		[ 105, 1, 1, 3, 'IITA-TMS-IBA30572'  ],
		[ 106, 1, 1, 4, 'IITA-TMS-IBA011412' ],
		[ 107, 1, 1, 5, 'TMEB693' ],
		[ 201, 2, 2, 1, 'BLANK' ],
		[ 202, 2, 2, 2, 'TMEB693' ],
		[ 203, 2, 2, 3, 'IITA-TMS-IBA980002' ],
		[ 204, 2, 2, 4, 'IITA-TMS-IBA980581' ],
		[ 205, 2, 2, 5, 'IITA-TMS-IBA011412' ],
		[ 206, 2, 2, 6, 'IITA-TMS-IBA30572'  ],
		[ 207, 2, 2, 7, 'TMEB419' ],
		[ 301, 3, 3, 1, 'BLANK' ],
		[ 302, 3, 3, 2, 'TMEB419' ],
		[ 303, 3, 3, 3, 'IITA-TMS-IBA30572'  ],
		[ 304, 3, 3, 4, 'TMEB693' ],
		[ 305, 3, 3, 5, 'IITA-TMS-IBA011412' ],
		[ 306, 3, 3, 6, 'IITA-TMS-IBA980002' ],
		[ 307, 3, 3, 7, 'IITA-TMS-IBA980581' ],
	);

	my @plots;
	for my $s (@spec) {
		my ($number, $block, $row, $col, $accession) = @$s;
		push @plots, {
			plot_name    => $prefix . $number,
			number       => $number,
			block        => $block,
			rep          => 1,
			row          => $row,
			col          => $col,
			accession    => $accession,
			is_control   => $number == 107 ? 1 : 0,
		};
	}

	return \@plots;
}

=head2 create_trial_from_plots

  my $trial_id = create_trial_from_plots('FM_Some_Trial', cassava_demo_layout('FM_Some_'));

Creates a field trial from an explicit list of plot specifications, as returned
by L</cassava_demo_layout>, and returns its id. Each specification is a hashref
of C<plot_name>, C<number>, C<block>, C<rep>, C<row>, C<col>, C<accession> and
C<is_control>.

Any options not understood here are passed through to L</create_test_trial>, so
C<description> and C<stock_type> work as they do there.

Plots with C<is_control> set are also given an C<additional_info> blob holding
C<{"is_a_control": 1}>. Setting C<is_a_control> alone writes only the C<is a
control> stock property, and the field map's controls panel reads the flag from
the blob, so a trial is only usable for that panel when both are present.

=cut

sub create_trial_from_plots {
	my ($trial_name, $plots, %opts) = @_;

	my %design;
	my $index = 0;
	for my $p (@$plots) {
		$design{ ++$index } = {
			plot_name    => $p->{plot_name},
			stock_name   => $p->{accession},
			plot_number  => $p->{number},
			block_number => $p->{block},
			rep_number   => $p->{rep},
			row_number   => $p->{row},
			col_number   => $p->{col},
			is_a_control => $p->{is_control} ? 1 : 0,
		};

		# TrialDesignStore only writes a plot's stock_additional_info blob when
		# the design carries additional_info, and the field map's controls panel
		# reads is_a_control from that blob. Set it for checks so a created
		# trial looks like one whose checks were marked after the fact.
		if ($p->{is_control}) {
			$design{$index}->{additional_info} = { is_a_control => 1 };
		}
	}

	return create_test_trial($trial_name, %opts, design => \%design);
}

=head2 add_trial_phenotypes

  my $trait_cvterm_id = add_trial_phenotypes($f, $trial_id, $trait_name, {
      FM_LR_103 => 601.518,
      FM_LR_104 => 221.6135,
  });

Stores phenotype values for the plots of a trial, creating the phenotyping
experiment each plot needs if it does not already have one. Returns the trait's
cvterm id.

C<$trait_name> is the full trait name as it appears in the C<cvterm> table, and
C<$trait_display_name> is what the field map shows in its view dropdown, which
BrAPI builds as C<name|db:accession>. Both are derived from the same cvterm, so
callers normally pass the trait's cvterm name and let this look the rest up.

A trial that has phenotype values is what the widget treats as having assayed
traits: C<get_traits_assayed> and the BrAPI observations endpoint both join
C<stock> to C<nd_experiment_stock> to C<nd_experiment_phenotype> to C<phenotype>
on C<cvalue_id>. The rows created here satisfy that shape, so the trait appears
in the view dropdown and its values colour the heatmap.

Values are written only for plots named in C<$values>. Any existing phenotype
row for the same plot and trait is replaced rather than duplicated, so calling
this again on a database an earlier run already touched leaves one row per plot.

=cut

sub add_trial_phenotypes {
	my ($fixture, $trial_id, $trait_name, $values) = @_;
	$fixture ||= $f;

	my $schema = $fixture->bcs_schema;
	my $dbh    = $fixture->dbh;

	# The trait cvterm must already exist in the ontology; we do not create it.
	my $trait_rs = $schema->resultset('Cv::Cvterm')->search({ name => $trait_name })
		or die "no cvterm row for trait '$trait_name'";
	my $trait = $trait_rs->first
		or die "Trait '$trait_name' not found in cvterm table";
	my $trait_cvterm_id = $trait->cvterm_id();

	my $phenotyping_experiment_type_id = SGN::Model::Cvterm
		->get_cvterm_row($schema, 'phenotyping_experiment', 'experiment_type')->cvterm_id();

	my $plot_type_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'plot', 'stock_type')->cvterm_id();

	# Reuse the trial's location so the phenotyping experiments are consistent
	# with the layout experiments already stored for the trial.
	my ($location_id) = $dbh->selectrow_array(<<'EOSQL', undef, $trial_id);
SELECT nd_geolocation_id
FROM nd_experiment
JOIN nd_experiment_project USING (nd_experiment_id)
WHERE project_id = ?
LIMIT 1
EOSQL
	$location_id ||= $dbh->selectrow_array('SELECT nd_geolocation_id FROM nd_geolocation ORDER BY nd_geolocation_id LIMIT 1');
	if (!$location_id) {
		die "No nd_geolocation row to attach phenotyping experiments to";
	}

	# date and operator live in the 'local' cv, which is where StorePhenotypes
	# puts them too (CXGN/Phenotypes/StorePhenotypes.pm).
	my $date_cvterm_id     = SGN::Model::Cvterm->get_cvterm_row($schema, 'date', 'local')->cvterm_id();
	my $operator_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($schema, 'operator', 'local')->cvterm_id();

	my $phenotype_ids = [];
	for my $plot_name (sort keys %$values) {
		my $plot = $schema->resultset('Stock::Stock')->find({ uniquename => $plot_name, type_id => $plot_type_id })
			or die "Plot '$plot_name' not found in trial $trial_id";
		my $plot_stock_id = $plot->stock_id();

		# Reuse an existing phenotyping experiment for this plot in this trial,
		# otherwise make one.
		my ($nd_experiment_id) = $dbh->selectrow_array(<<'EOSQL', undef, $plot_stock_id, $trial_id, $phenotyping_experiment_type_id);
SELECT ne.nd_experiment_id
FROM nd_experiment ne
JOIN nd_experiment_stock nes ON nes.nd_experiment_id = ne.nd_experiment_id
JOIN nd_experiment_project nepp ON nepp.nd_experiment_id = ne.nd_experiment_id
WHERE nes.stock_id = ? AND nepp.project_id = ? AND ne.type_id = ?
LIMIT 1
EOSQL

		if (!$nd_experiment_id) {
			my $experiment = $schema->resultset('NaturalDiversity::NdExperiment')->create({
				nd_geolocation_id => $location_id,
				type_id           => $phenotyping_experiment_type_id,
			});
			$nd_experiment_id = $experiment->nd_experiment_id();

			$schema->resultset('NaturalDiversity::NdExperimentStock')->create({
				nd_experiment_id => $nd_experiment_id,
				stock_id         => $plot_stock_id,
				type_id          => $phenotyping_experiment_type_id,
			});
			$schema->resultset('NaturalDiversity::NdExperimentProject')->create({
				nd_experiment_id => $nd_experiment_id,
				project_id       => $trial_id,
			});
			for my $prop ([ $date_cvterm_id, '2017-04-21_21:11:28' ], [ $operator_cvterm_id, 'janedoe' ]) {
				$schema->resultset('NaturalDiversity::NdExperimentprop')->create({
					nd_experiment_id => $nd_experiment_id,
					type_id          => $prop->[0],
					value            => $prop->[1],
					rank             => 0,
				});
			}
		}

		# Replace any existing value for this plot and trait.
		my $old_phenotype_ids = $dbh->selectcol_arrayref(<<'EOSQL', undef, $nd_experiment_id, $trait_cvterm_id);
SELECT phenotype_id
FROM nd_experiment_phenotype
JOIN phenotype USING (phenotype_id)
WHERE nd_experiment_id = ? AND phenotype.cvalue_id = ?
EOSQL
		for my $old_id (@$old_phenotype_ids) {
			$schema->resultset('NaturalDiversity::NdExperimentPhenotype')->search({ phenotype_id => $old_id })->delete();
			$schema->resultset('Phenotype::Phenotype')->search({ phenotype_id => $old_id })->delete();
		}

		# phenotype.uniquename carries a UNIQUE index, so it has to differ per
		# plot and per trait even though nothing reads it back.
		my $phenotype = $schema->resultset('Phenotype::Phenotype')->create({
			uniquename    => "Stock: $plot_stock_id, trait: $trait_name, trial: $trial_id",
			observable_id => $trait_cvterm_id,
			cvalue_id     => $trait_cvterm_id,
			value         => $values->{$plot_name},
		});
		$schema->resultset('NaturalDiversity::NdExperimentPhenotype')->create({
			nd_experiment_id => $nd_experiment_id,
			phenotype_id     => $phenotype->phenotype_id(),
		});
		push @$phenotype_ids, $phenotype->phenotype_id();
	}

	return $trait_cvterm_id;
}

=head2 set_trial_spatial_adjustments

  set_trial_spatial_adjustments($f, $trial_id, $trait_id, {
      FM_HT_103 => -5.0,
      FM_HT_104 =>  5.0,
  });

Stores the spatially corrected trait adjustments the widget reads when it
offers the C<(corrected)> and C<(adjustment)> views in the layout dropdown.
C<$trait_id> is the assayed trait the adjustments belong to, and
C<$adjustments> maps plot name to adjustment value.

Only plots named in C<$adjustments> get an entry. Plots without a phenotype
value are not part of the heatmap at all, so they need no adjustment: the two
views select their values from the same observations as the raw view.

Replaces any adjustments already stored for the trial, so repeated runs
converge on the table given here.

=cut

sub set_trial_spatial_adjustments {
	my ($fixture, $trial_id, $trait_id, $adjustments) = @_;
	$fixture ||= $f;

	my %by_plot;
	for my $plot_name (keys %$adjustments) {
		$by_plot{$plot_name} = { "$trait_id" => $adjustments->{$plot_name} };
	}

	my $cvterm = SGN::Model::Cvterm->get_cvterm_row($fixture->bcs_schema,
		'spatially_corrected_trait_adjustments_json', 'project_property');

	$fixture->bcs_schema->resultset('Project::Projectprop')->search({
		project_id => $trial_id,
		type_id    => $cvterm->cvterm_id(),
	})->delete_all();
	$fixture->bcs_schema->resultset('Project::Projectprop')->create({
		project_id => $trial_id,
		type_id    => $cvterm->cvterm_id(),
		value      => encode_json(\%by_plot),
		rank       => 0,
	});

	return;
}

sub create_trial_with_stock_type {
	my ($trial_name, $stock_type, $stock_names_aref) = @_;
	return create_test_trial($trial_name, stock_type => $stock_type, stocks => $stock_names_aref);
}

sub create_trial_with_overlapping_plots {
	my ($trial_name, $stock_names_aref) = @_;
	return create_test_trial($trial_name,
		stock_type  => 'accessions',
		stocks      => $stock_names_aref,
		description => 'Fieldmap test trial for overlapping plots',
		design      => {
			1 => { plot_name => "${trial_name}_Plot_101", stock_name => $stock_names_aref->[0], plot_number => 101, block_number => 1, rep_number => 1, row_number => 1, col_number => 1, is_a_control => 0 },
			2 => { plot_name => "${trial_name}_Plot_102", stock_name => $stock_names_aref->[1], plot_number => 102, block_number => 1, rep_number => 1, row_number => 1, col_number => 1, is_a_control => 0 },
			3 => { plot_name => "${trial_name}_Plot_103", stock_name => $stock_names_aref->[2], plot_number => 103, block_number => 1, rep_number => 1, row_number => 1, col_number => 2, is_a_control => 0 },
			4 => { plot_name => "${trial_name}_Plot_201", stock_name => $stock_names_aref->[3], plot_number => 201, block_number => 2, rep_number => 1, row_number => 2, col_number => 1, is_a_control => 0 },
			5 => { plot_name => "${trial_name}_Plot_202", stock_name => $stock_names_aref->[4] || $stock_names_aref->[0], plot_number => 202, block_number => 2, rep_number => 1, row_number => 2, col_number => 2, is_a_control => 0 },
		},
	);
}

sub create_trial_with_intercrop_plots {
	my ($trial_name, $primary_accessions_aref, $intercrop_accessions_aref) = @_;
	return create_test_trial($trial_name,
		stock_type        => 'accessions',
		stocks            => $primary_accessions_aref,
		intercrop_stocks  => $intercrop_accessions_aref,
		description       => 'Fieldmap test trial for intercrop',
		intercrop_mapping => {
			"${trial_name}_Plot_101" => [ $intercrop_accessions_aref->[0] ],
			"${trial_name}_Plot_202" => [ $intercrop_accessions_aref->[0], $intercrop_accessions_aref->[1] ],
		},
	);
}

sub create_trial_with_direct_plants {
	my ($trial_name, $stock_names_aref) = @_;

	my $trial_id = create_test_trial($trial_name,
		stock_type  => 'accessions',
		stocks      => $stock_names_aref,
		description => 'Fieldmap test trial for direct plant grid',
	);

	my $plant_type_cvterm   = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'plant', 'stock_type');
	my $plant_of_cvterm     = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'plant_of', 'stock_relationship');
	my $plant_number_cvterm = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'plant_number', 'stock_property');
	my $plant_index_cvterm  = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'plant_index_number', 'stock_property');
	my $row_number_cvterm   = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'row_number', 'stock_property');
	my $col_number_cvterm   = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'col_number', 'stock_property');
	my $organism            = $f->bcs_schema->resultset('Organism::Organism')->first();

	my $field_layout_cvterm = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'field_layout', 'experiment_type');
	my $exp_project = $f->bcs_schema->resultset('NaturalDiversity::NdExperimentProject')->search({
		project_id => $trial_id,
	})->first;
	my $nd_experiment_id = $exp_project ? $exp_project->nd_experiment_id : undef;

	# Define plant layouts: Plot 101 is a full 2x2 grid; Plot 102 omits (row 2, col 1) as an empty slot
	my @plots_and_plants = (
		[ "${trial_name}_Plot_101", [ [1, 1, 1], [2, 1, 2], [3, 2, 1], [4, 2, 2] ] ],
		[ "${trial_name}_Plot_102", [ [1, 1, 1], [2, 1, 2], [3, 2, 2] ] ],
	);

	for my $entry (@plots_and_plants) {
		my ($plot_name, $plant_coords) = @$entry;
		my $plot = $f->bcs_schema->resultset('Stock::Stock')->find({ uniquename => $plot_name });
		next unless $plot;

		for my $c (@$plant_coords) {
			my ($p, $row, $col) = @$c;
			my $plant_name = "${plot_name}_plant_${p}";
			my $plant = $f->bcs_schema->resultset('Stock::Stock')->create({
				uniquename  => $plant_name,
				name        => $plant_name,
				type_id     => $plant_type_cvterm->cvterm_id,
				organism_id => $organism->organism_id,
			});
			$f->bcs_schema->resultset('Stock::StockRelationship')->create({
				subject_id => $plot->stock_id,
				object_id  => $plant->stock_id,
				type_id    => $plant_of_cvterm->cvterm_id,
			});
			for my $prop (
				[ $plant_number_cvterm->cvterm_id, $p ],
				[ $plant_index_cvterm->cvterm_id,  $p ],
				[ $row_number_cvterm->cvterm_id,   $row ],
				[ $col_number_cvterm->cvterm_id,   $col ],
			) {
				$f->bcs_schema->resultset('Stock::Stockprop')->create({
					stock_id => $plant->stock_id,
					type_id  => $prop->[0],
					value    => "$prop->[1]",
					rank     => 0,
				});
			}
			if ($nd_experiment_id) {
				$f->bcs_schema->resultset('NaturalDiversity::NdExperimentStock')->create({
					nd_experiment_id => $nd_experiment_id,
					stock_id         => $plant->stock_id,
					type_id          => $field_layout_cvterm ? $field_layout_cvterm->cvterm_id : 0,
				});
			}
		}
	}

	for my $term_name ('project_has_plant_entries', 'has_plant_entries') {
		my $cvterm = eval { SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, $term_name, 'project_property') };
		if ($cvterm) {
			$f->bcs_schema->resultset('Project::Projectprop')->update_or_create({
				project_id => $trial_id,
				type_id    => $cvterm->cvterm_id,
				value      => '1',
				rank       => 0,
			});
		}
	}

	my $trial_layout = CXGN::Trial::TrialLayout->new({
		schema          => $f->bcs_schema,
		trial_id        => $trial_id,
		experiment_type => 'field_layout',
	});

	return $trial_id;
}

sub create_trial_with_geo_coordinates {
	my ($trial_name, $stock_names_aref) = @_;

	my $trial_id = create_test_trial($trial_name,
		stock_type  => 'accessions',
		stocks      => $stock_names_aref,
		description => 'Fieldmap test trial for geo layout',
	);

	my $stock_geo_json_cvterm = SGN::Model::Cvterm->get_cvterm_row($f->bcs_schema, 'plot_geo_json', 'stock_property');

	my %plot_coords = (
		"${trial_name}_Plot_101" => [ [ [32.580, 0.340], [32.581, 0.340], [32.581, 0.341], [32.580, 0.341], [32.580, 0.340] ] ],
		"${trial_name}_Plot_102" => [ [ [32.581, 0.340], [32.582, 0.340], [32.582, 0.341], [32.581, 0.341], [32.581, 0.340] ] ],
		"${trial_name}_Plot_201" => [ [ [32.580, 0.341], [32.581, 0.341], [32.581, 0.342], [32.580, 0.342], [32.580, 0.341] ] ],
		"${trial_name}_Plot_202" => [ [ [32.581, 0.341], [32.582, 0.341], [32.582, 0.342], [32.581, 0.342], [32.581, 0.341] ] ],
	);

	for my $plot_name (keys %plot_coords) {
		my $plot = $f->bcs_schema->resultset('Stock::Stock')->find({ uniquename => $plot_name });
		next unless $plot;

		my $geo_json = {
			type => 'Feature',
			geometry => {
				type => 'Polygon',
				coordinates => $plot_coords{$plot_name},
			},
			properties => {
				plot_name => $plot_name,
			}
		};

		$plot->create_stockprops({
			$stock_geo_json_cvterm->name() => encode_json($geo_json),
		});
	}

	my $trial_layout = CXGN::Trial::TrialLayout->new({
		schema          => $f->bcs_schema,
		trial_id        => $trial_id,
		experiment_type => 'field_layout',
	});

	return $trial_id;
}

sub reload_trial_fieldmap {
	my $trial_id = shift;
	$t->get_ok("/breeders/trial/$trial_id", "Navigate to trial page: $trial_id");
	$t->click_ok('pheno_heatmap_onswitch', 'id', 'Open fieldmap section');
	$t->wait_for_working_dialog();
	$t->find_element_ok('//*[@id="' . $svg_id . '"]', 'xpath', 'Find fieldmap SVG');
}

=head2 expected_layout_csv

  my $csv = expected_layout_csv($f,
      trial_id    => 165,
      rows        => 7,
      cols        => 4,
      columns     => ['Accession Name', 'Plot Number'],
      invert_rows => 1,
      top_border  => 1, left_border => 1, right_border => 1, bottom_border => 0,
  );

Rebuilds the spatial layout CSV the widget downloads, for a trial and a given
layout state, and returns it as a string.

The downloaded CSV is built in the browser from the grid the widget is
displaying, so it follows the layout settings as well as the trial: cells are
keyed by each plot's own row and column, so a gap inside a row stays a gap
rather than pulling the next row's plots forward. C<rows> and C<cols> are the
bounds the widget is currently showing, which is what the row and column
headers and the border rows are drawn from.

This exists so a test can assert on the CSV without committing a fixture which
only matches one database - such a fixture has to name the plots and quote their
stock ids.

C<columns> takes the widget's own checkbox labels (from the Download Spatial
Layout Customizer modal). The order of the lines within a cell follows the
widget's order, not the order given here. C<Seedlot Name> is accepted but adds
nothing, because the widget does not render it.

C<recalculate> says the grid was renumbered by a dimension change rather than
read back from the layout. That recalculation happens in the browser and is
never submitted, so the coordinates in the database still describe the previous
grid; setting this lays the plots out serpentine over C<rows> and C<cols> in
ascending plot number, which is what the widget displays. Leave it unset when
the grid only differs from the stored layout by rotation or inverting, since
those transform the display without moving the plots in the database.

C<x_reversed> and C<y_reversed> mirror the axis orientation flags a trial can
store, which flip the end a row or column number counts from.

=cut

# Assemble the CSV from plots already in the order the widget lays them out
# (ascending plot number). Kept apart from the database lookup so the arithmetic
# can be exercised without a fixture.
sub _layout_csv_from_plots {
	my ($plots, %opts) = @_;

	my $rows = $opts{rows};
	my $cols = $opts{cols};
	die "expected_layout_csv needs rows and cols" unless $rows && $cols;

	my $min_col = 1;
	my $min_row = 1;
	my $max_col = $cols;
	my $max_row = $rows;

	my %wanted = map { $_ => 1 } @{ $opts{columns} || [] };
	my @value_for = (
		[ 'Accession Name' => sub { $_[0]->{accession_name} } ],
		[ 'Plot Name'      => sub { $_[0]->{plot_name} } ],
		[ 'Plot ID'        => sub { $_[0]->{plot_id} } ],
		[ 'Plot Number'    => sub { $_[0]->{plot_number} } ],
		[ 'Family'         => sub { $_[0]->{family_name} } ],
		[ 'Cross'          => sub { $_[0]->{cross_name} } ],
	);

	# Where each plot sits in the grid. Normally that is the coordinate the
	# layout stores. Changing the dimensions, though, makes the widget
	# recalculate every coordinate serpentine over the new bounds without
	# writing anything back, so for that case the displayed positions have to
	# be recomputed here: C<recalculate> says which, and plots are laid out in
	# ascending plot number, which is the order the widget fills them in.
	my %position;
	if ($opts{recalculate}) {
		my $idx = 0;
		for my $row ($min_row .. $max_row) {
			my $relative = 1 + $row - $min_row;
			my @cols_in_order = ($relative % 2 == 0)
				? reverse($min_col .. $max_col)
				: ($min_col .. $max_col);
			for my $col (@cols_in_order) {
				last if $idx > $#$plots;
				$position{ $plots->[$idx] } = [ $row, $col ];
				$idx++;
			}
		}
	} else {
		for my $plot (@$plots) {
			my $row = $plot->{row_number};
			my $col = $plot->{col_number};
			next unless defined $row && defined $col;
			next if $row < $min_row || $row > $max_row;
			next if $col < $min_col || $col > $max_col;
			$position{$plot} = [ $row, $col ];
		}
	}

	# Cells are keyed by position, so a gap inside a row stays a gap instead of
	# pulling the next row's plots forward.
	my @grid;
	for my $plot (@$plots) {
		my $at = $position{$plot} or next;

		my @lines;
		for my $spec (@value_for) {
			next unless $wanted{ $spec->[0] };
			my $value = $spec->[1]->($plot);
			push @lines, $value if defined $value && length $value;
		}
		$grid[ $at->[0] - $min_row ][ $at->[1] - $min_col ] = join("\n", @lines);
	}

	my $invert_rows = $opts{invert_rows} ? 1 : 0;
	my $invert_cols = $opts{invert_cols} ? 1 : 0;
	my $y_reversed  = $opts{y_reversed}  ? 1 : 0;
	my $x_reversed  = $opts{x_reversed}  ? 1 : 0;

	# Borders are drawn on the edge the user sees, so inverting swaps which
	# stored edge they apply to.
	my $border_top    = $opts{top_border}    ? 1 : 0;
	my $border_bottom = $opts{bottom_border} ? 1 : 0;
	my $border_left   = $opts{left_border}   ? 1 : 0;
	my $border_right  = $opts{right_border}  ? 1 : 0;
	my $eff_top    = $invert_rows ? $border_bottom : $border_top;
	my $eff_bottom = $invert_rows ? $border_top    : $border_bottom;
	my $eff_left   = $invert_cols ? $border_right  : $border_left;
	my $eff_right  = $invert_cols ? $border_left   : $border_right;

	my $label = defined $opts{border_label} ? $opts{border_label} : 'Border';
	my $quote = sub { defined $_[0] ? qq{"$_[0]"} : '""' };

	# Column headers are the stored column numbers, in the order displayed.
	my @columns_in_order = ($invert_cols == $x_reversed)
		? ($min_col .. $max_col)
		: reverse($min_col .. $max_col);
	my @header = map { "$_" } @columns_in_order;
	unshift @header, '' if $eff_left;
	push    @header, '' if $eff_right;

	my @rows_as_displayed = $invert_rows ? @grid : reverse @grid;

	my $csv = '';

	# A full row of border cells. A blank label yields an empty quoted cell,
	# which is how the widget renders the "empty" border style.
	my @border_row = map { $quote->($label) } @columns_in_order;
	unshift @border_row, $quote->($label) if $eff_left;
	push    @border_row, $quote->($label) if $eff_right;
	unshift @border_row, '';

	$csv = join(',', @border_row) . "\n" . $csv if $eff_top;

	my $row_number = 0;
	for my $display_row (@rows_as_displayed) {
		my @cells = map { $quote->($_) } @{ $display_row || [] };
		for my $i (0 .. $#columns_in_order) {
			$cells[$i] = '""' if !defined $cells[$i];
		}

		@cells = reverse @cells if $invert_cols;
		unshift @cells, $quote->($label) if $eff_left;
		push    @cells, $quote->($label) if $eff_right;

		my $label_for_row = ($invert_rows != $y_reversed)
			? $min_row + $row_number
			: $max_row - $row_number;

		$csv .= join(',', $label_for_row, @cells) . "\n";
		$row_number++;
	}

	$csv .= join(',', @border_row) . "\n" if $eff_bottom;

	# The header is written last, so it ends up above any top border row.
	$csv = join(',', 'Rows/Columns', @header) . "\n" . $csv;

	return $csv;
}

sub expected_layout_csv {
	my ($fixture, %opts) = @_;

	my $trial_id = $opts{trial_id} or die "expected_layout_csv needs a trial_id";

	my $layout = CXGN::Trial::TrialLayout->new({
		schema          => $fixture->bcs_schema,
		trial_id        => $trial_id,
		experiment_type => 'field_layout',
	});
	my $design = $layout->get_design || {};

	# The widget lays plots out in ascending plot number, which is the level
	# code it reads from BrAPI.
	my @plots = map {
		my $p = $design->{$_};
		{
			plot_name      => $p->{plot_name},
			plot_id        => $p->{plot_id},
			plot_number    => $p->{plot_number},
			row_number     => $p->{row_number},
			col_number     => $p->{col_number},
			accession_name => $p->{accession_name},
			family_name    => $p->{family_name},
			cross_name     => $p->{cross_name},
		}
	} sort { $a <=> $b } grep { /^\d+$/ } keys %$design;

	$opts{border_label} = 'Border' unless defined $opts{border_label};
	$opts{border_label} = '' if $opts{border_label} eq 'empty';

	return _layout_csv_from_plots(\@plots, %opts);
}
