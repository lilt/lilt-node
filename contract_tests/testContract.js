// Contract tests: call the SDK's public API classes against a Prism mock server built
// from spec/openapi-bundled.yaml. A call only succeeds if the request (path, query,
// body, content type, credentials) is valid per the spec, and the test then checks the
// response deserialised into the SDK's model type. No network beyond localhost.
const expect = require('expect.js');
const LiltNode = require(process.cwd() + '/src/index');

const BASE_PATH = 'http://127.0.0.1:' + (process.env.PRISM_PORT || 4010);

function basicClient() {
  const client = new LiltNode.ApiClient();
  client.basePath = BASE_PATH;
  client.authentications['BasicAuth'].username = 'test-key';
  client.authentications['BasicAuth'].password = 'test-key';
  return client;
}

function legacyKeyClient() {
  const client = new LiltNode.ApiClient();
  client.basePath = BASE_PATH;
  client.authentications['ApiKeyAuth'].apiKey = 'test-key';
  return client;
}

describe('contract: authentication', function () {
  it('BasicAuth: username and password are accepted', async function () {
    const languages = await new LiltNode.LanguagesApi(basicClient()).getLanguages();
    expect(languages).to.be.a(LiltNode.LanguagesResponse);
  });

  it('legacy ApiKeyAuth: apiKey alone is accepted (sent as HTTP Basic)', async function () {
    const languages = await new LiltNode.LanguagesApi(legacyKeyClient()).getLanguages();
    expect(languages).to.be.a(LiltNode.LanguagesResponse);
  });

  it('no credentials: the mock rejects the call with 401 (control: auth is enforced)', async function () {
    const client = new LiltNode.ApiClient();
    client.basePath = BASE_PATH;
    let error = null;
    try {
      await new LiltNode.LanguagesApi(client).getLanguages();
    } catch (e) {
      error = e;
    }
    expect(error).to.be.ok();
    expect(error.status).to.be(401);
  });
});

describe('contract: operations', function () {
  const client = basicClient();

  it('GET list: ProjectsApi.getProjects() returns Project models', async function () {
    const projects = await new LiltNode.ProjectsApi(client).getProjects();
    expect(projects).to.be.an('array');
    expect(projects.length).to.be.greaterThan(0);
    projects.forEach((p) => expect(p).to.be.a(LiltNode.Project));
  });

  it('GET with query parameters: ProjectsApi.getProjects({ id, srclang, trglang })', async function () {
    const projects = await new LiltNode.ProjectsApi(client).getProjects({ id: 448, srclang: 'en', trglang: 'fr' });
    expect(projects).to.be.an('array');
    projects.forEach((p) => expect(p).to.be.a(LiltNode.Project));
  });

  it('GET with query parameters: MemoriesApi.getMemory({ id })', async function () {
    const memories = await new LiltNode.MemoriesApi(client).getMemory({ id: 1234 });
    expect(memories).to.be.an('array');
    memories.forEach((m) => expect(m).to.be.a(LiltNode.Memory));
  });

  it('POST JSON body: ProjectsApi.createProject(ProjectCreateParameters)', async function () {
    const body = new LiltNode.ProjectCreateParameters('Contract test project', 1234);
    const project = await new LiltNode.ProjectsApi(client).createProject(body);
    expect(project).to.be.a(LiltNode.Project);
  });

  it('POST JSON body: MemoriesApi.createMemory(MemoryCreateParameters)', async function () {
    const body = new LiltNode.MemoryCreateParameters('Contract test memory', 'en', 'fr');
    const memory = await new LiltNode.MemoriesApi(client).createMemory(body);
    expect(memory).to.be.a(LiltNode.Memory);
  });

  it('file upload: FilesApi.uploadFile(name, body) sends the raw file as the body', async function () {
    const file = await new LiltNode.FilesApi(client).uploadFile('contract-test.txt', Buffer.from('Hello world.\n'));
    expect(file).to.be.a(LiltNode.SourceFile);
  });

  it('DELETE: ProjectsApi.deleteProject({ id })', async function () {
    const result = await new LiltNode.ProjectsApi(client).deleteProject({ id: 448 });
    expect(result).to.be.a(LiltNode.ProjectDeleteResponse);
  });

  it('DELETE: MemoriesApi.deleteMemory(id)', async function () {
    const result = await new LiltNode.MemoriesApi(client).deleteMemory(1234);
    expect(result).to.be.a(LiltNode.MemoryDeleteResponse);
  });
});
