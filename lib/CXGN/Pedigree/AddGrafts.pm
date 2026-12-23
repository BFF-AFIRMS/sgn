

=head1 NAME

CXGN::Pedigree::AddPedigrees - a module to add pedigrees to accessions.

=head1 USAGE

 my $pedigree_add = CXGN::Stock::AddPedigrees->new({ schema => $schema, pedigrees => \@pedigrees} );
 my $validated = $pedigree_add->validate_pedigrees(); #is true when all of the pedigrees are valid and the accessions they point to exist in the database.
 $pedigree_add->add_pedigrees();

=head1 DESCRIPTION

Adds an array of pedigrees. The stock names used in the pedigree must already exist in the database, and the verify function does this check.   This module is intended to be used in independent loading scripts and interactive dialogs.

=head1 AUTHORS

 Jeremy D. Edwards (jde22@cornell.edu)

=cut

package CXGN::Pedigree::AddGrafts;

use Moose;

use Try::Tiny;
use Data::Dumper;
use CXGN::Stock::StockLookup;
use SGN::Model::Cvterm;

#class_type 'Pedigree', { class => 'Bio::GeneticRelationships::Pedigree' };
has 'schema' => (
		 is       => 'rw',
		 isa      => 'DBIx::Class::Schema',
		 predicate => 'has_schema',
		 required => 1,
		);

=head2 get/set_pedigrees()

 Usage:
 Desc:         provide a hash of accession_names as keys and pedigree objects as values
 Ret:
 Args:
 Side Effects:
 Example:

=cut

has 'scion' => (isa => 'Str', is => 'rw', required => 1);
has 'rootstock' => (isa => 'Str|Undef', is => 'rw', required => 0);
has 'uniquename' => (isa => 'Str', is => 'rw', required => 1);

sub add_graft {
    my $self = shift;
    my $schema = $self->schema();

    # Run initial validation
    my $validation_result = $self->validate_graft();
    if (defined $validation_result->{errors} && scalar @{$validation_result->{errors}}){
        return $validation_result;
    }

    my $transaction_error = "";
    my $scion = $self->scion();
    my $rootstock = $self->rootstock();
    my $uniquename = $self->uniquename();
    my $graft_id;
    
    my $coderef = sub {
        # Create graft stock record
        my $accession_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($self->schema(), 'accession', 'stock_type')->cvterm_id();
        my $scion_row = $self->schema->resultset('Stock::Stock')->find({uniquename => $scion});
        my $graft_row = $self->schema->resultset('Stock::Stock')->create({
            name => $uniquename,
            uniquename => $uniquename,
            type_id => $accession_cvterm_id,
            organism_id => $scion_row->organism_id(),
        });
        $graft_id = $graft_row->stock_id();

        # Create stock relationship to scion
        my $scion_of_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($self->schema(), 'scion_of', 'stock_relationship')->cvterm_id();
        $self->schema()->resultset('Stock::StockRelationship')->find_or_create({
            type_id => $scion_of_cvterm_id,
            object_id => $graft_id,
            subject_id => $scion_row->stock_id(),
            value => 'clone',
        });

        # Create stock relationship to rootstock (optional)
        if (defined $rootstock) {
            my $rootstock_row = $self->schema->resultset('Stock::Stock')->find({uniquename => $rootstock});
            my $rootstock_of_cvterm_id = SGN::Model::Cvterm->get_cvterm_row($self->schema(), 'rootstock_of', 'stock_relationship')->cvterm_id();
            $self->schema()->resultset('Stock::StockRelationship')->find_or_create({
                type_id => $rootstock_of_cvterm_id,
                object_id => $graft_row->stock_id(),
                subject_id => $rootstock_row->stock_id(),
                value => 'clone',
            });
        }
    };

    # try to add graft records in a transaction
    try {
        print STDERR "Performing database operations... \n";
        $self->schema()->txn_do($coderef);
        print STDERR "Done.\n";
    } catch {
        $transaction_error =  $_;
    };

    if ($transaction_error) {
        print STDERR "Transaction error creating grafts: $transaction_error\n";
        return { errors => ["Transaction error creating grafts: $transaction_error"] };
    }
    print STDERR "Returning new graft $uniquename\n";
    return { uniquename => $uniquename, stock_id => $graft_id};
}

sub validate_graft {
    my $self = shift;
    
    my $schema = $self->schema();
    my @errors;
    my @missing_accessions;
    my @grafts_already_present;

	my $scion = $self->scion();
	my $rootstock = $self->rootstock();
	my $uniquename = $self->uniquename();

	if ($uniquename eq ''){
		push @errors, "Unknown graft accession: Uniquename cannot be an empty string ('')";
	}
	if ($scion eq ''){
		push @errors, "$uniquename: Scion cannot be an empty string ('').";
	}
    # Rootstock is optional, make missing value consistent as undefined
    if ($rootstock eq ''){
        $self->rootstock(undef);
    }

	if (defined $rootstock && $scion eq $rootstock){
		push @errors, "$uniquename: Scion and rootstock are the same ($scion).";
	}

	# Validate parental scion
    my $scion_row = $schema->resultset('Stock::Stock')->find( { uniquename => $scion });
    if (!$scion_row) {
	    push @missing_accessions, $scion;
	    push @errors, "$uniquename: Parental scion does not exist in the database ($scion).";
    }
    
	# Validate parental rootstock
	my $rootstock_row;
	if (defined $rootstock && $rootstock ne ''){
		$rootstock_row = $schema->resultset('Stock::Stock')->find( { uniquename => $rootstock });
		if (!$rootstock_row) {
			push @missing_accessions, $rootstock;
			push @errors, "$uniquename: Parental rootstock does not exist in the database ($rootstock).";
		}
	}
    
	# Validate new graft
	my $graft_row = $schema->resultset('Stock::Stock')->find( { uniquename => $uniquename });
	if ($graft_row) {
	    push @grafts_already_present, $uniquename;
	    push @errors, "$uniquename: Accession already exists in the database.";
	}

	return { errors => \@errors, missing_accessions => \@missing_accessions, grafts_already_present => \@grafts_already_present  };
}



#######
1;
#######
