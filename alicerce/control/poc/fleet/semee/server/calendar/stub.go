// Package calendar: substituto da Beta. Integração Google Calendar é Premium.
package calendar

import (
	"context"
	"log/slog"
	"time"

	"github.com/fleetdm/fleet/v4/server/fleet"
)

type GoogleCalendarConfig struct {
	Context           context.Context
	IntegrationConfig *fleet.GoogleCalendarIntegration
	Logger            *slog.Logger
	ServerURL         string
}
type GoogleCalendar struct{}

func NewGoogleCalendar(*GoogleCalendarConfig) *GoogleCalendar { return &GoogleCalendar{} }
func RemoteError(error) (bool, int, string)                  { return false, 0, "" }
func (*GoogleCalendar) Configure(string) error               { return fleet.ErrMissingLicense }
func (*GoogleCalendar) CreateEvent(time.Time, fleet.CalendarGenBodyFn, fleet.CalendarCreateEventOpts) (*fleet.CalendarEvent, error) {
	return nil, fleet.ErrMissingLicense
}
func (*GoogleCalendar) GetAndUpdateEvent(*fleet.CalendarEvent, fleet.CalendarGenBodyFn, fleet.CalendarGetAndUpdateEventOpts) (*fleet.CalendarEvent, bool, error) {
	return nil, false, fleet.ErrMissingLicense
}
func (*GoogleCalendar) UpdateEventBody(*fleet.CalendarEvent, fleet.CalendarGenBodyFn) (string, error) {
	return "", fleet.ErrMissingLicense
}
func (*GoogleCalendar) DeleteEvent(*fleet.CalendarEvent) error      { return fleet.ErrMissingLicense }
func (*GoogleCalendar) StopEventChannel(*fleet.CalendarEvent) error { return fleet.ErrMissingLicense }
func (*GoogleCalendar) Get(*fleet.CalendarEvent, string) (interface{}, error) {
	return nil, fleet.ErrMissingLicense
}
