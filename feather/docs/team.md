---
layout: page
title: Team
description: Meet the developers and staff who build and maintain the Feather Framework for RedM.
---

<script setup>
// Avatars are self-hosted 192px WebP copies (docs/public/team) so the page
// stays fast. Swap the file when someone changes their picture.
import {
  VPTeamPage,
  VPTeamPageTitle,
  VPTeamMembers,
  VPTeamPageSection
} from 'vitepress/theme'

const developers = [
    {
        avatar: '/team/bytesizd.webp',
        name: 'Bytesizd',
        title: 'Founder/Developer',
        links: [
          { icon: 'github', link: 'https://github.com/andrewr3k' },
          { icon: 'youtube', link: 'https://www.youtube.com/channel/UCmuccaVOwak0R3m0q9dyodA' },
          { icon: 'twitch', link: 'https://www.twitch.tv/bytesizd' }
        ]
    },
    {
        avatar: '/team/apollyon.webp',
        name: 'Apollyon',
        title: 'Lead Developer',
        links: [
          { icon: 'github', link: 'https://github.com/JusCampin' }
        ]
    },
    {
        avatar: '/team/savsin.webp',
        name: 'SavSin',
        title: 'Developer',
        links: [
          { icon: 'github', link: 'https://github.com/DavFount' }
        ]
    },
    {
        avatar: '/team/iseeyoucopy.webp',
        name: 'iseeyoucopy',
        title: 'Developer',
        links: [
          { icon: 'github', link: 'https://github.com/iseeyoucopy' }
        ]
    }
]

const staff = [
    {
        avatar: '/team/charlie.webp',
        name: 'Charlie',
        title: 'Staff',
        links: [
        ]
    }
]

const retired = [
    {
        avatar: '/team/jake2k4.webp',
        name: 'Jake2k4',
        title: 'Developer/Project Manager',
        links: [
          { icon: 'github', link: 'https://github.com/jakeyboi1' },
          { icon: 'youtube', link: 'https://youtube.com/@Jake2k4-id9ym' }
        ]
    },
    {
        avatar: '/team/jannings.webp',
        name: 'Jannings',
        title: 'Developer',
        links: [
          { icon: 'github', link: 'https://github.com/BurntJannings' }
        ]
    },
    {
        avatar: '/team/elzetia.webp',
        name: 'Elzetia',
        title: 'Staff',
        links: [
          { icon: 'github', link: 'https://github.com/elzetia' }
        ]
    },
    {
        avatar: '/team/fistsoffury.webp',
        name: 'Fistsoffury',
        title: 'Staff',
        links: [
          { icon: 'github', link: 'https://github.com/Fistsofury' }
        ]
    }
]
</script>

<VPTeamPage>
  <VPTeamPageTitle>
    <template #title>Team</template>
    <template #lead>Feather is built in the open by a small group of developers and staff. Anyone can open a pull request or join the Discord.</template>
  </VPTeamPageTitle>
  <VPTeamPageSection>
    <template #title>Developers</template>
    <template #members>
     <VPTeamMembers size="medium" :members="developers" />
    </template>
  </VPTeamPageSection>
  <VPTeamPageSection>
    <template #title>Staff</template>
    <template #members>
      <VPTeamMembers size="medium" :members="staff" />
    </template>
  </VPTeamPageSection>
  <VPTeamPageSection>
    <template #title>Retired</template>
    <template #lead>Past contributors who helped build Feather.</template>
    <template #members>
      <VPTeamMembers size="small" :members="retired" />
    </template>
  </VPTeamPageSection>
</VPTeamPage>
