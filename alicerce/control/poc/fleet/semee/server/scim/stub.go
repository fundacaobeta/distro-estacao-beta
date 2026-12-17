// Package scim: substituto da Beta. SCIM é Premium e não é servido. As rotas padrão do SCIM 2.0
// (RFC 7644) são registradas só para a validação de rotas do Fleet, e respondem 404.
package scim

import (
	"net/http"

	"github.com/fleetdm/fleet/v4/server/fleet"
	"github.com/fleetdm/fleet/v4/server/platform/endpointer"
	kithttp "github.com/go-kit/kit/transport/http"
)

func RegisterSCIM(...any) error { return fleet.ErrMissingLicense }

func RegisterValidationRoutes(r *endpointer.Router, _ []kithttp.ServerOption) {
	ep := &endpointer.CommonEndpointer[any]{Router: r}
	raiz := "/api/_version_/fleet/scim"
	for _, p := range []string{"/Schemas", "/ServiceProviderConfig", "/ResourceTypes"} {
		ep.HandleHTTPHandler(raiz+p, http.NotFoundHandler(), http.MethodGet)
	}
	for _, rec := range []string{"/Users", "/Groups"} {
		ep.HandleHTTPHandler(raiz+rec, http.NotFoundHandler(), http.MethodGet)
		ep.HandleHTTPHandler(raiz+rec, http.NotFoundHandler(), http.MethodPost)
		for _, m := range []string{http.MethodGet, http.MethodPut, http.MethodPatch, http.MethodDelete} {
			ep.HandleHTTPHandler(raiz+rec+"/{id}", http.NotFoundHandler(), m)
		}
	}
}
