package game

import (
	"context"
	"errors"
	"log/slog"
	"sync"
	"sync/atomic"
)

type migratedStore interface {
	Store
	Migrated(context.Context) (bool, error)
}

// Practice keeps games in memory while the database has no game table yet, then
// uses the database from the first request that finds the table, with no restart.
// Kupe Apps run no migration Job, so a new app starts with an empty database.
type Practice struct {
	migratedStore
	memory *Memory
	logger *slog.Logger
	warn   sync.Once
	ready  atomic.Bool
}

func NewPractice(database migratedStore, logger *slog.Logger) *Practice {
	return &Practice{migratedStore: database, memory: NewMemory(), logger: logger}
}

// Persistent reports whether new games and scores go to the database.
func (p *Practice) Persistent() bool { return p.ready.Load() }

// current picks the store for new games. A database error is returned, never
// hidden: only a database that answers and has no table means practice mode.
func (p *Practice) current(ctx context.Context) (Store, error) {
	if p.ready.Load() {
		return p.migratedStore, nil
	}
	migrated, err := p.Migrated(ctx)
	if err != nil {
		return nil, err
	}
	if !migrated {
		p.warn.Do(func() {
			p.logger.WarnContext(ctx, "the database has no game table yet, so games and scores are temporary",
				slog.String("table", "kupe_games"))
		})
		return p.memory, nil
	}
	if p.ready.CompareAndSwap(false, true) {
		p.logger.InfoContext(ctx, "games and scores are saved in the database")
	}
	return p.migratedStore, nil
}

func (p *Practice) Create(ctx context.Context, id string, s State) error {
	store, err := p.current(ctx)
	if err != nil {
		return err
	}
	return store.Create(ctx, id, s)
}

func (p *Practice) Change(ctx context.Context, id string, fn func(*State) error) (State, error) {
	// A game that began in memory is finished there, even after the migration.
	// Its score stays in memory and is not on the database's leaderboard.
	s, err := p.memory.Change(ctx, id, fn)
	if !errors.Is(err, ErrNotFound) {
		return s, err
	}
	store, err := p.current(ctx)
	if err != nil {
		return State{}, err
	}
	return store.Change(ctx, id, fn)
}

func (p *Practice) Scores(ctx context.Context) ([]Score, error) {
	store, err := p.current(ctx)
	if err != nil {
		return nil, err
	}
	return store.Scores(ctx)
}
