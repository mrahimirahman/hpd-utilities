// Under `ng serve` (port 4200) the backend runs separately on :8080. Everywhere else
// (nginx on 8081, incl. opening it from the server itself via localhost) /api is same-origin.
const isDevServer = typeof window !== 'undefined' && window.location.port === '4200';

export const API_BASE_URL = isDevServer ? 'http://localhost:8080/api' : '/api';
