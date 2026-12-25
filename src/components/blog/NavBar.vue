<template>
  <b-navbar>
    <template #brand>
      <b-navbar-item tag="router-link" :to="{ path: '/' }">
        <g-image alt="Example image" src="~/images/evgeny-kon-500x500-v2.jpeg" width="30" />
      </b-navbar-item>
    </template>
    <template #start>
      <b-navbar-dropdown label="Pet Projects 👾">
        <b-navbar-item href="https://evgenykon.github.io/effus-ui/">
          Effus UI
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/music-tools/">
          Music Tools
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/three-body-problem/">
          Three Body Problem
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/life-game-fork/">
          'Life' browser game
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/nukeopp/">
          Nuclear Opposition
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/alert-data-to-sound-mapping/">
          Astronomy Alert Notificator
        </b-navbar-item>
          <b-navbar-item href="https://evgenykon.github.io/escape-map-game/">
          Escape Map Game
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/globe-cannon/">
          Global Delivery (globe cannon)
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/self-testing/">
          Self Testing
        </b-navbar-item>
        <b-navbar-item href="https://evgenykon.github.io/flat-earth/">
          Flat Earth: discussion link
        </b-navbar-item>
      </b-navbar-dropdown>
    </template>
    <template #end>
      <b-navbar-item href="https://github.com/evgenykon">
        Github
      </b-navbar-item>
    </template>
  </b-navbar>
</template>

<script>
export default {
  name: "NavBar"
}
</script>

<style scoped>

</style>