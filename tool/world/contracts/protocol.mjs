import { places } from '../src/harumachi.mjs';
export function bridge(session, send, receive) {
  let incoming = 0,
    outgoing = 0;
  return {
    report({ frames, p95, max }) {
      send(JSON.stringify({ v: 1, session, seq: ++outgoing, type: 'walkStats', frames, p95, max }));
    },
    clock(hour, offset) {
      if (Number.isInteger(hour) && hour >= 0 && hour < 24 && [0, 6, 12, 18].includes(offset))
        send(JSON.stringify({ v: 1, session, seq: ++outgoing, type: 'clock', hour, offset }));
    },
    location(place) {
      if (place === 'street' || Object.hasOwn(places, place))
        send(JSON.stringify({ v: 1, session, seq: ++outgoing, type: 'location', place }));
    },
    emit(type) {
      if (!['ready', 'interactionRequested', 'guestRequested', 'rendererLost'].includes(type)) return;
      send(JSON.stringify({ v: 1, session, seq: ++outgoing, type }));
    },
    accept(raw) {
      if (typeof raw !== 'string' || raw.length > 256) return;
      let event;
      try {
        event = JSON.parse(raw);
      } catch {
        return;
      }
      if (
        event?.v !== 1 ||
        event.session !== session ||
        event.seq !== incoming + 1 ||
        (!(
          typeof event.type === 'string' &&
          event.type.startsWith('go:') &&
          Object.hasOwn(places, event.type.slice(3))
        ) &&
          !['focusNpc', 'focusGuest', 'festival', 'reaction', 'resumeWalk', 'reduce', 'normal'].includes(
            event.type,
          ))
      )
        return;
      incoming++;
      receive(event.type);
    },
  };
}
