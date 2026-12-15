
package CXGN::List::Validate::Plugin::Traits;

use Moose;
use Data::Dumper;
use SGN::Model::Cvterm;

sub name {
    return "traits";
}

sub validate {
    my $self = shift;
    my $schema = shift;
    my $list = shift;
    my $validator = shift;
    my $context = SGN::Context->new;
    my @missing;
    my @wrong_ids;
    my @not_variables;
    my @synonyms;
    my @ambiguous_synonyms;

#    print STDERR "LIST: ".Data::Dumper::Dumper($list);

# Expects $terms to be full trait names e.g. root weight|CO_334:0000012
# For postcomposed terms expects full trait names e.g. tissue metabolite unit time|COMP:0000015

    foreach my $term (@$list) {
        #print STDERR $term."\n";

        my @parts = split (/\|/ , $term);
        my ($db_name, $accession) = split ":", pop @parts;
        my $trait_name = join '|', @parts;
        if(!$context->get_conf('list_trait_require_id')) {
            $trait_name = $term;
        }

        $accession =~ s/\s+$//;
        $accession =~ s/^\s+//;
        $db_name =~ s/\s+$//;
        $db_name =~ s/^\s+//;
        $trait_name =~ s/\s+$//;
        $trait_name =~ s/^\s+//;

        if (!$context->get_conf('list_trait_require_id') && ($db_name eq '' || $db_name eq $trait_name)) {
          $db_name = $context->get_conf('trait_ontology_db_name');
        }

        my $db_rs = $schema->resultset("General::Db")->search( { 'me.name' => $db_name });
        my ($db, $rs);
        my $is_missing = 0;
        my $is_not_variable = 0;
        my $missing_reason;
        if ($db_rs->count() == 0) {
            $is_missing = 1;
            $missing_reason = "at db $db_name";
        } else {
            $db = $db_rs->first();
            my $query = {
                'dbxref.db_id' => $db->db_id(),
            };

            if (!$context->get_conf('list_trait_require_id') && $accession eq '') {
                $query->{'me.name'} = $trait_name;
            } else {
                $query->{'dbxref.accession'} = $accession;
            }
            if ( ($db_name eq 'COMP' || $db_name eq 'COMP_EXP_TREATMENT') && $validator->{composable_validation_check_name} ) {
                $query->{'me.name'} = $trait_name;
            }
            $rs = $schema->resultset("Cv::Cvterm")->search($query, {'join' => 'dbxref'});

            if ($rs->count == 0) {
                $is_missing = 1;
                $missing_reason = "at cvterm rs from accession $accession point 2";
            } else {
                my $rs_var = $rs->search_related('cvterm_relationship_subjects', {'type.name' => 'VARIABLE_OF'}, { 'join' => 'type'});
                if ($rs_var->count == 0) {
                    $is_missing = 1;
                    $is_not_variable = 1;
                    $missing_reason = "at variable check point 3";
                }
            }
        }

        # A trait may also be referred to by one of its synonyms rather than by its
        # name and id, e.g. "rtwt" instead of "fresh root weight|CO_334:0000012".
        #
        if ( $is_missing && !$is_not_variable ) {
            my $synonym_term = $trait_name ne '' ? $trait_name : $term;
            my $synonym_rows = SGN::Model::Cvterm->get_trait_cvterm_rows_from_synonym($schema, $synonym_term);

            if ( scalar(@$synonym_rows) == 1 ) {
                push @synonyms, {
                    original_term => $term,
                    matching_term => SGN::Model::Cvterm::get_trait_from_cvterm_id($schema, $synonym_rows->[0]->cvterm_id(), 'extended')
                };
                $is_missing = 0;
            }
            elsif ( scalar(@$synonym_rows) > 1 ) {
                push @ambiguous_synonyms, {
                    original_term => $term,
                    matching_terms => [ map { SGN::Model::Cvterm::get_trait_from_cvterm_id($schema, $_->cvterm_id(), 'extended') } @$synonym_rows ]
                };
                $is_missing = 0;
            }
        }

        if ( $is_missing ) {
            print STDERR "Problem found with term $term $missing_reason\n" if $missing_reason;
            push @missing, $term;
        }

        # Try to find matching id and term by name for missing trait
        if ( $is_missing && $db ) {
            my $rs_match = $schema->resultset("Cv::Cvterm")->search(
                {
                    'dbxref.db_id' => $db->db_id(),
                    'me.name' => $trait_name,
                    'type.name' => 'VARIABLE_OF'
                },
                {
                    'join' => [ 'dbxref', {'cvterm_relationship_subjects' => 'type'} ],
                    '+select' => 'dbxref.accession',
                    '+as' => 'accession'
                }
            );
            if ( $rs_match->count == 1 ) {
                my $m = $rs_match->first();
                push @wrong_ids, {
                    original_term => $term,
                    matching_id => $db_name . ':' . $m->get_column('accession'),
                    matching_term => $trait_name . '|' . $db_name . ':' . $m->get_column('accession')
                }
            }
        }

        # Try to find matching variable from a trait term
        if ( $is_missing && $is_not_variable ) {
            my $rs_var = $rs->search_related(
                'cvterm_relationship_objects',
                { 'type.name' => 'VARIABLE_OF' },
                {
                    'join' => ['type', 'subject'],
                    '+select' => ['subject.cvterm_id', 'subject.name'],
                    '+as' => ['subject_id', 'subject_name']
                }
            );
            if ( $rs_var->count > 0 ) {
                while (my $m = $rs_var->next() ) {
                    my $cvterm_id = $m->subject_id();
                    my $dbxref_rs = $schema->resultset("Cv::Cvterm")->search({ cvterm_id => $cvterm_id })->search_related("dbxref")->first();
                    push @not_variables, {
                        original_term => $term,
                        matching_name => $m->get_column('subject_name'),
                        matching_id => $db_name . ':' . $dbxref_rs->get_column('accession'),
                        matching_term => $m->get_column('subject_name') . '|' . $db_name . ':' . $dbxref_rs->get_column('accession')
                    }
                }
            }
        }

    }
    print STDERR Dumper \@missing;
    print STDERR Dumper \@wrong_ids;
    return {
        missing => \@missing,
        wrong_ids => \@wrong_ids,
        not_variables => \@not_variables,
        synonyms => \@synonyms,
        ambiguous_synonyms => \@ambiguous_synonyms
    };
}

1;
