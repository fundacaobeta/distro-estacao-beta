import { createElement } from 'react';
import { loader } from 'fumadocs-core/source';
import { icons } from 'lucide-react';
import { docs } from '../.source/server';

export const source = loader({
  baseUrl: '/tecnico',
  source: docs.toFumadocsSource(),
  icon(icon) {
    if (icon && icon in icons) {
      return createElement(icons[icon as keyof typeof icons]);
    }
  }
});
