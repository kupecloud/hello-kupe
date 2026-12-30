package game

import (
	"context"
	"errors"
	"log/slog"
	"strings"
	"testing"
	"time"
)

// fakeDatabase fails every game request until it is migrated, as Postgres does.
type fakeDatabase struct {
	*Memory
	migrated bool
	down     error
}

func (f *fakeDatabase) Persistent() bool           { return true }
func (f *fakeDatabase) Ping(context.Context) error { return f.down }
func (f *fakeDatabase) Migrated(context.Context) (bool, error) {
	return f.migrated && f.down == nil, f.down
}
func (f *fakeDatabase) check() error {
	if f.down != nil {
		return f.down
	}
	if !f.migrated {
		return errors.New(`relation "kupe_games" does not exist`)
	}
	return nil
}
func (f *fakeDatabase) Create(ctx context.Context, id string, s State) error {
	if err := f.check(); err != nil {
		return err
	}
	return f.Memory.Create(ctx, id, s)
}
func (f *fakeDatabase) Change(ctx context.Context, id string, fn func(*State) error) (State, error) {
	if err := f.check(); err != nil {
		return State{}, err
	}
	return f.Memory.Change(ctx, id, fn)
}
func (f *fakeDatabase) Scores(ctx context.Context) ([]Score, error) {
	if err := f.check(); err != nil {
		return nil, err
	}
	return f.Memory.Scores(ctx)
}

func nameGame(t *testing.T, store Store, id, name string) {
	t.Helper()
	if _, err := store.Change(context.Background(), id, func(s *State) error { s.Name = name; return nil }); err != nil {
		t.Fatalf("Change(%s) = %v", id, err)
	}
}

func TestPracticeUntilMigrated(t *testing.T) {
	ctx := context.Background()
	db := &fakeDatabase{Memory: NewMemory()}
	var log strings.Builder
	store := NewPractice(db, slog.New(slog.NewTextHandler(&log, nil)))

	if err := store.Create(ctx, "early", knownGame()); err != nil {
		t.Fatalf("Create before the migration = %v, want practice mode", err)
	}
	nameGame(t, store, "early", "Practice")
	scores, err := store.Scores(ctx)
	if err != nil || len(scores) != 1 || scores[0].Name != "Practice" || store.Persistent() {
		t.Fatalf("practice scores = %v, %v, persistent %v", scores, err, store.Persistent())
	}
	if _, err = store.Change(ctx, "unknown", func(*State) error { return nil }); !errors.Is(err, ErrNotFound) {
		t.Fatalf("unknown game = %v, want ErrNotFound", err)
	}

	db.migrated = true
	if err = store.Create(ctx, "late", knownGame()); err != nil {
		t.Fatal(err)
	}
	if _, saved := db.games["late"]; !saved || !store.Persistent() {
		t.Fatal("a game started after the migration must be saved in the database")
	}
	nameGame(t, store, "late", "Saved")
	if scores, err = store.Scores(ctx); err != nil || len(scores) != 1 || scores[0].Name != "Saved" {
		t.Fatalf("database scores = %v, %v", scores, err)
	}
	// The game under way when the table appeared can still be finished.
	if _, err = store.Change(ctx, "early", func(s *State) error { return s.Flip(0, time.Now()) }); err != nil {
		t.Fatalf("practice game after the migration = %v", err)
	}
	if n := strings.Count(log.String(), "level=WARN"); n != 1 {
		t.Errorf("practice mode warnings = %d, want 1", n)
	}
	if n := strings.Count(log.String(), "saved in the database"); n != 1 {
		t.Errorf("switch-over messages = %d, want 1", n)
	}
}

func TestPracticeDoesNotHideDatabaseErrors(t *testing.T) {
	ctx := context.Background()
	down := errors.New("connection refused")
	for _, migrated := range []bool{false, true} {
		store := NewPractice(&fakeDatabase{Memory: NewMemory(), migrated: migrated, down: down}, slog.New(slog.DiscardHandler))
		store.ready.Store(migrated)
		if err := store.Create(ctx, "id", knownGame()); !errors.Is(err, down) {
			t.Errorf("Create = %v, want the database error", err)
		}
		if _, err := store.Scores(ctx); !errors.Is(err, down) {
			t.Errorf("Scores = %v, want the database error", err)
		}
		if _, err := store.Change(ctx, "id", func(*State) error { return nil }); !errors.Is(err, down) {
			t.Errorf("Change = %v, want the database error", err)
		}
		if err := store.Ping(ctx); !errors.Is(err, down) {
			t.Errorf("Ping = %v, want the database error", err)
		}
	}
}
